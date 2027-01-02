local stub = require("stub")
local H = require("pu_harness")

-- The measuring, the texture pool, the paint lifecycle, the options module, the media
-- registry and the look's color specs: the design-independent infrastructure. Nothing here
-- draws a look. PenUltimate UI draws nothing by default.

local function fakeFrame(l, r, t, b, scale)
    local f = { l = l, r = r, t = t, b = b }
    function f:GetLeft() return self.l end
    function f:GetRight() return self.r end
    function f:GetTop() return self.t end
    function f:GetBottom() return self.b end
    function f:GetWidth() return self.r - self.l end
    function f:GetHeight() return self.t - self.b end
    function f:GetEffectiveScale() return scale or 1 end
    return f
end

local function load(opts)
    local DUI, ns = stub.LoadPlugin(opts or { module = true })
    return DUI, ns
end

-- == Geometry ==

T.test("geometry: Px and SizePx follow Daylight UI's pixel unit", function()
    local DUI, ns = load()
    local f = fakeFrame(0, 200, 100, 0)
    local unit = DUI.Pixel.Unit(f)
    T.near(ns.Geometry.Px(f, 3), 3 * unit, 1e-9, "Px")
    local w, h = ns.Geometry.SizePx(f)
    T.near(w, 200 / unit, 1e-9, "width in px")
    T.near(h, 100 / unit, 1e-9, "height in px")
end)

T.test("geometry: SizePx gives nil for a frame it cannot read", function()
    local _, ns = load()
    T.eq(ns.Geometry.SizePx(nil), nil, "nil")
    T.eq(ns.Geometry.SizePx({}), nil, "no methods")
    local bad = fakeFrame(0, 10, 10, 0)
    function bad:GetWidth() error("restricted") end
    T.eq(ns.Geometry.SizePx(bad), nil, "a read that errors")
    local unset = fakeFrame(0, 10, 10, 0)
    function unset:GetHeight() return nil end
    T.eq(ns.Geometry.SizePx(unset), nil, "an unset height")
    local secret = fakeFrame(0, 10, 10, 0)
    local realSecret = _G.issecretvalue
    _G.issecretvalue = function(v) return v == 777 end
    function secret:GetWidth() return 777 end
    local w = ns.Geometry.SizePx(secret)
    _G.issecretvalue = realSecret
    T.eq(w, nil, "a secret width")
end)

T.test("geometry: ScreenRect reads edges in screen pixels and refuses secrets", function()
    local DUI, ns = load()
    local f = fakeFrame(10, 110, 90, 40)
    local u = DUI.Pixel.Unit(f)
    local l, r, t, b = ns.Geometry.ScreenRect(f)
    T.near(l, 10 / u, 1e-9); T.near(r, 110 / u, 1e-9); T.near(t, 90 / u, 1e-9); T.near(b, 40 / u, 1e-9)
    local unset = fakeFrame(0, 10, 10, 0)
    function unset:GetLeft() return nil end
    T.eq(ns.Geometry.ScreenRect(unset), nil, "an unplaced region")
    local realSecret = _G.issecretvalue
    _G.issecretvalue = function(v) return v == 55 end
    local secret = fakeFrame(0, 10, 10, 0)
    function secret:GetTop() return 55 end
    local got = ns.Geometry.ScreenRect(secret)
    _G.issecretvalue = realSecret
    T.eq(got, nil, "a secret edge")
end)

T.test("geometry: RectIn is whole pixels from the anchor's top left, y down", function()
    local DUI, ns = load()
    local anchor = fakeFrame(100, 300, 500, 450)
    local u = DUI.Pixel.Unit(anchor)
    local inner = fakeFrame(120, 220, 480, 460)
    local R = ns.Geometry.RectIn(anchor, inner)
    T.eq(R.l, math.floor(20 / u + 0.5), "left")
    T.eq(R.r, math.floor(120 / u + 0.5), "right")
    T.eq(R.t, math.floor(20 / u + 0.5), "top")
    T.eq(R.b, math.floor(40 / u + 0.5), "bottom")
    local unset = fakeFrame(0, 10, 10, 0)
    function unset:GetLeft() return nil end
    T.eq(ns.Geometry.RectIn(anchor, unset), nil, "region unread")
    T.eq(ns.Geometry.RectIn(unset, inner), nil, "anchor unread")
end)

T.test("geometry: At places a texture in pixels from the frame's top left", function()
    local DUI, ns = load()
    local f = fakeFrame(0, 100, 100, 0)
    local u = DUI.Pixel.Unit(f)
    local points = {}
    local t = { SetPoint = function(_, ...) points[#points + 1] = { ... } end }
    ns.Geometry.At(t, f, 4, 6, 10, 20)
    T.eq(#points, 2)
    T.eq(points[1][1], "TOPLEFT"); T.near(points[1][4], 4 * u, 1e-9); T.near(points[1][5], -6 * u, 1e-9)
    T.eq(points[2][1], "BOTTOMRIGHT"); T.near(points[2][4], 14 * u, 1e-9); T.near(points[2][5], -26 * u, 1e-9)
    points = {}
    ns.Geometry.At(t, f, 4, 6, 10, 20, 1, 2)
    T.near(points[1][4], 3 * u, 1e-9, "offset by ox"); T.near(points[1][5], -4 * u, 1e-9, "offset by oy")
end)

-- == Render ==

T.test("render: the pool makes a texture once, reuses it and sweeps what a pass skipped", function()
    local _, ns = load()
    local holder = CreateFrame("Frame", nil, UIParent)
    local v = ns.Render.NewView(holder)
    T.truthy(v.layer, "a layer frame inside the holder")
    local a = ns.Render.Tex(v, "a", "ARTWORK", 1)
    local b = ns.Render.Tex(v, "b", "ARTWORK", 1)
    T.truthy(a ~= b, "one texture per key")
    T.truthy(a:IsShown() and b:IsShown(), "both shown")
    ns.Render.Sweep(v)
    ns.Render.Tex(v, "a", "ARTWORK", 1)
    ns.Render.Sweep(v)
    T.truthy(a:IsShown(), "a was used by the second pass")
    T.falsy(b:IsShown(), "b was not, so the sweep hid it")
    T.eq(ns.Render.Tex(v, "a", "ARTWORK", 1), a, "the same texture again")
    ns.Render.HideView(v)
    T.falsy(a:IsShown(), "HideView hides all")
    ns.Render.HideView(nil)
end)

T.test("render: Execute draws a two-color gradient item from its two named colors", function()
    local _, ns = load()
    local v = ns.Render.NewView(CreateFrame("Frame", nil, UIParent), { id = "g" })
    local list = ns.Style.PanelContext({ lo = { 0.2, 0.3, 0.4 }, hi = { 0.6, 0.7, 0.8 } })
    list[1] = { key = "g1", host = "g", layer = "BACKGROUND", sub = 3, x = 0, y = 0, w = 10, h = 6, alpha = 0.5,
        tint = { a = "hi" }, grad = { "VERTICAL", from = "lo", to = "hi" } }
    ns.Render.Execute(v, list)
    local t = v.jk.g1

    -- The fake game keeps the last SetGradient as __gradient { orientation, minColor, maxColor }.

    local function grad()
        local g = rawget(t, "__gradient")
        T.truthy(g, "the fake game records SetGradient as __gradient")
        return g and ("%s %.1f,%.1f,%.1f %.1f,%.1f,%.1f"):format(g[1], g[2].r, g[2].g, g[2].b, g[3].r, g[3].g, g[3].b) or ""
    end
    T.eq(grad(), "VERTICAL 0.2,0.3,0.4 0.6,0.7,0.8", "from at the bottom, to at the top")
    T.eq(t:GetAlpha(), 0.5, "the item's alpha")
    T.eq(select(2, t:GetDrawLayer()), 3)
    list.colors.hi = { 0.9, 0.9, 0.9 }
    ns.Render.Execute(v, list)
    T.eq(grad(), "VERTICAL 0.2,0.3,0.4 0.9,0.9,0.9", "a changed end color is set again")
    list[1].grad = nil
    ns.Render.Execute(v, list)
    T.eq((grad():gsub("^%u+ ", "")), "0.9,0.9,0.9 0.9,0.9,0.9", "a plain item flattens the gradient to its own color")
end)

T.test("render: painters run in order on Draw, and none are registered by default", function()
    local _, ns = load()
    local holder = CreateFrame("Frame", nil, UIParent)
    local v = ns.Render.NewView(holder)
    ns.Render.Draw(v)
    T.eq(next(v.tex), nil, "nothing is drawn with no painter")
    local order = {}
    local p1 = ns.Render.AddPainter(function() order[#order + 1] = 1 end)
    local p2 = ns.Render.AddPainter(function(view)
        order[#order + 1] = 2
        ns.Render.Tex(view, "k", "ARTWORK", 0)
    end)

    -- Adding a painter registers the unit paint, which paints Daylight UI's unit frames first.
    order = {}
    ns.Render.Draw(v)
    T.eq(table.concat(order, ","), "1,2")
    T.truthy(v.tex.k:IsShown(), "the painter's texture is shown")
    T.truthy(ns.Render.RemovePainter(p2), "removed")
    T.falsy(ns.Render.RemovePainter(p2), "removed once")
    ns.Render.Draw(v)
    T.falsy(v.tex.k:IsShown(), "a pass that skips k hides it")
    ns.Render.RemovePainter(p1)
end)

-- == Frames ==

-- Q6 (owner, 2026-12-05): with no painter the unit paint is inert, so it is not registered.
-- This replaces "a unit frame gets a view, with no texture, while no painter is registered",
-- which asserted that registration. Render, Frames.Paint and FrameMade stay for the
-- action-button assessment.
T.test("frames: P1 with no painter, no unit paint is registered and no view is made", function()
    local DUI, ns = load({ module = true, actionbars = true })
    stub.SetUnits({ player = { name = "Me", class = "WARRIOR", friend = true } })
    stub.RunTimers()
    local f = DUI.API.GetUnitFrame("player")
    T.truthy(f, "Daylight UI's player frame")
    T.falsy(ns.Frames.Painting(), "no unit paint registered")
    T.eq(ns.Frames.Views()[f], nil, "no view on the unit frame")
    T.eq(ns.Frames.Made()[f], "unit", "FrameMade recorded the frame's kind")
    T.eq(#stub.errors, 0, "no error reached the handler")
end)

T.test("frames: P1 the first painter registers the unit paint once; removing the last ends it", function()
    local DUI, ns = load({ module = true, actionbars = true })
    stub.SetUnits({ player = { name = "Me", class = "WARRIOR", friend = true } })
    stub.RunTimers()
    local f = DUI.API.GetUnitFrame("player")
    local paints, offs = 0, 0
    local paint, off = ns.me.Paint, DUI.API.Off
    ns.me.Paint = function(...) paints = paints + 1; return paint(...) end
    DUI.API.Off = function(...) offs = offs + 1; return off(...) end
    local p1 = ns.Render.AddPainter(function() end)
    stub.RunTimers()
    T.eq(paints, 1, "the first painter registers the paint")
    T.truthy(ns.Frames.Painting())
    local v = ns.Frames.Views()[f]
    T.truthy(v and v.parts and v.parts.health, "the unit frame gets a view with the paint's parts")
    local p2 = ns.Render.AddPainter(function() end)
    T.eq(paints, 1, "a second painter registers nothing more")
    ns.Render.RemovePainter(p1)
    T.truthy(ns.Frames.Painting(), "one painter left keeps it")
    T.eq(offs, 0)
    ns.Render.RemovePainter(p2)
    T.falsy(ns.Frames.Painting(), "the last painter gone ends it")
    T.eq(offs, 1, "the paint handle is given back")
    ns.me.Paint, DUI.API.Off = paint, off
end)

T.test("frames: P2 the Enabled toggle asks Daylight UI for one style repaint each way, for its accent, and a painter that claims nothing adds none", function()
    local DUI, ns = load({ module = true, actionbars = true })
    stub.SetUnits({ player = { name = "Me", class = "WARRIOR", friend = true } })
    -- Narrowed fixture (2026-12-08): General is set to the Daylight UI font, which holds no font
    -- (Media.ApplyGeneral), so the toggle repaints only for what painters claim. With the default
    -- General the toggle also releases and retakes Daylight UI's General font hold, and this test
    -- does not count those repaints. test_workspace covers the hold and its release ("general
    -- font: held on Daylight UI's General font..."), not their repaint count.
    ns.Media.GeneralStore(true).font = "general"
    ns.Media.ApplyGeneral()
    stub.RunTimers()
    local asks = 0
    local notify = DUI.NotifyStyleChanged
    DUI.NotifyStyleChanged = function(...) asks = asks + 1; return notify(...) end
    DUI:Set("PenUltimateUI", "enabled", false)
    DUI:Set("PenUltimateUI", "enabled", true)
    T.eq(asks, 2, "no painter")
    asks = 0
    local p = ns.Render.AddPainter(function() end)
    DUI:Set("PenUltimateUI", "enabled", false)
    DUI:Set("PenUltimateUI", "enabled", true)
    ns.Render.RemovePainter(p)
    T.eq(asks, 2, "a painter that claims nothing")
    DUI.NotifyStyleChanged = notify
end)

T.test("frames: Enabled off hides the view and stops the paint, on brings it back", function()
    local DUI, ns = load({ module = true, actionbars = true })
    stub.SetUnits({ player = { name = "Me", class = "WARRIOR", friend = true } })
    stub.RunTimers()
    local f = DUI.API.GetUnitFrame("player")
    local painted = 0
    local p = ns.Render.AddPainter(function(v) painted = painted + 1; ns.Render.Tex(v, "m", "ARTWORK", 0) end)
    ns.Frames.Repaint()
    T.truthy(painted > 0, "Repaint draws the live views")
    local v = ns.Frames.Views()[f]
    T.truthy(v.tex.m:IsShown(), "the painter's texture shows")
    DUI:Set("PenUltimateUI", "enabled", false)
    T.falsy(v.tex.m:IsShown(), "off hides PenUltimate UI's textures at once")
    local n = painted
    ns.Frames.Repaint()
    T.eq(painted, n, "a repaint while off draws nothing")
    DUI:Set("PenUltimateUI", "enabled", true)
    stub.RunTimers()
    T.truthy(painted > n, "on paints again")
    ns.Render.RemovePainter(p)
end)

-- == Options ==

T.test("options: the module has an Enabled switch, default on", function()
    local _, ns = load()
    T.eq(ns.DEFAULTS.enabled, true)
    T.eq(ns.Get("enabled"), true)
    T.eq(type(ns.mod), "table", "OnEnable stored the module")
end)

T.test("options: the public page has no Developer Studio entry", function()
    local _, ns = load()
    T.eq(rawget(_G, "PenUltimateUI"), ns, "the namespace is the global PenUltimate UI")
    T.isnil(ns.DevOpen)
    local fh = assert(io.open((rawget(_G, "PU_ROOT") or "") .. "Options.lua", "rb"))
    local src = fh:read("*a")
    fh:close()
    T.falsy(src:find("Open Developer Studio", 1, true), "no Studio row; the Studio opens with /pld")
    T.falsy(src:find(".Dev", 1, true), "nothing reaches for the developer addon")
end)

-- == Media and Style ==

T.test("media: the 005-E bars and the shipped fonts are on disk, Pieces empty, BarFile falls back to flat", function()
    local _, ns = load()
    T.eq(next(ns.Media.Pieces), nil, "Pieces is empty")
    local fonts = 0
    for key, file in pairs(ns.Media.Fonts) do
        fonts = fonts + 1
        local f = io.open(stub.PLUGIN_DIR .. file:sub(#ns.Media.ROOT + 1):gsub("\\", "/"), "rb")
        T.truthy(f, key .. " is on disk")
        if f then f:close() end
        T.truthy(ns.Media.FONT_NAMES[key], key .. " has a menu name")
    end
    T.eq(fonts, 12, "Comic Letters, Smash, Standard, Text, Title, Slant Fine and Slant, the three Comic Page fonts, Comic Bubble and Comic Shout")
    T.truthy(io.open(stub.PLUGIN_DIR .. "Media/Fonts/OFL.txt", "rb"), "the licence ships with the fonts")
    T.truthy(io.open(stub.PLUGIN_DIR .. "Media/Fonts/Komika.txt", "rb"), "so do the comic letters' own words")
    local asap = io.open(stub.PLUGIN_DIR .. "Media/Fonts/OFL-AsapCondensed.txt", "rb")
    T.truthy(asap and asap:read("*a"):find("The Asap Project Authors", 1, true), "Asap's licence ships beside it")
    if asap then asap:close() end
    for file, by in pairs({ BalsamiqSans = "The Balsamiq Sans Project Authors", Bangers = "The Bangers Project Authors" }) do
        local f = io.open(stub.PLUGIN_DIR .. "Media/Fonts/OFL-" .. file .. ".txt", "rb")
        T.truthy(f and f:read("*a"):find(by, 1, true), file .. "'s licence ships beside it")
        if f then f:close() end
    end
    local n = 0
    for key, file in pairs(ns.Media.Bars) do
        n = n + 1
        local disk = file:sub(#ns.Media.ROOT + 1):gsub("\\", "/")
        disk = stub.PLUGIN_DIR .. disk
        local f = io.open(disk, "rb")
        T.truthy(f, key .. " is on disk at " .. disk)
        if f then f:close() end
    end
    T.eq(n, 5, "Soft Relief, Embedded, Glass, Inlay, Porcelain")
    for key, file in pairs(ns.Media.Backs) do
        local f = io.open(stub.PLUGIN_DIR .. file:sub(#ns.Media.ROOT + 1):gsub("\\", "/"), "rb")
        T.truthy(f, key .. " track field is on disk")
        if f then f:close() end
    end
    for key, file in pairs(ns.Media.Shades) do
        local disk = stub.PLUGIN_DIR .. file:sub(#ns.Media.ROOT + 1):gsub("\\", "/")
        local f = io.open(disk, "rb")
        T.truthy(f, key .. " shade is on disk at " .. disk)
        if f then f:close() end
        T.truthy(ns.Media.SHADE_SPAN[key] > 0, key .. " has a span")
    end
    T.eq(#ns.Media.MATERIALS, 6, "Flat plus the five files")
    T.eq(ns.Media.BarBack("SoftRelief"), ns.Media.WHITE, "only Porcelain has a track field")
    T.eq(ns.Media.BarFile("Flat"), ns.Media.WHITE, "Flat is the white texture")
    T.eq(ns.Media.BarFile("nothing"), ns.Media.WHITE)
    T.eq(ns.Media.ROOT, "Interface\\AddOns\\PenUltimateUI\\")
    T.eq(ns.Media.BarName("SoftRelief"), "Comic Relief")
    T.eq(ns.Media.BarName("Flat"), "Flat")
end)

T.test("look: cream mode and explicit colors for Study 006", function()
    local _, ns = load()
    local item = { tint = { a = "m.health" } }
    local r, g, b = ns.Style.JunctionColor(item, { mode = "cream" })
    local c = ns.Style.JUNCTION_CREAM
    T.eq(r, c[1]); T.eq(g, c[2]); T.eq(b, c[3])
    r, g, b = ns.Style.JunctionColor(item, { mode = "owner", roles = { ["m.health"] = "health" },
                                            colors = { ["m.health"] = { 0, 1, 0.6 } } })
    T.eq(r, 0); T.eq(g, 1); T.eq(b, 0.6)
    T.eq(ns.Style.MATERIAL_CEILING, 0.72)
    T.eq(ns.Style.MATERIAL_DEPTH, 0.15)
end)

T.test("look: Color gives the accent, or the unit's class color", function()
    local DUI, ns = load()
    stub.SetUnits({ player = { name = "Me", class = "WARRIOR", friend = true } })
    local r, g, b = DUI.API.Accent()
    T.truthy(select(2, UnitClass("player")), "the stub's player has a class")
    local ar, ag, ab = ns.Style.Color("accent")
    T.eq(ar, r); T.eq(ag, g); T.eq(ab, b)
    local dr, dg, db = ns.Style.Color("anything else")
    T.eq(dr, r); T.eq(dg, g); T.eq(db, b)
    local cr, cg, cb = ns.Style.Color("class")
    local pr, pg, pb = DUI.API.ClassColor(select(2, UnitClass("player")))
    T.eq(cr, pr); T.eq(cg, pg); T.eq(cb, pb)
end)

-- == Fonts: families with alphabet fallback ==

T.test("fonts: text takes a cached font family, never SetFont, and keeps its color, shadow and justify", function()
    local _, ns = load()
    local made = {}
    _G.CreateFontFamily = function(name, members)
        local obj = { name = name, members = members }
        made[#made + 1] = obj
        return obj
    end
    local f = CreateFrame("Frame", nil, UIParent)
    local fs = ns.Render.Text(f)
    local setFont = 0
    local orig = fs.SetFont
    fs.SetFont = function(...) setFont = setFont + 1 return orig(...) end
    local given
    fs.SetFontObject = function(_, o) given = o end
    fs:SetTextColor(0.2, 0.4, 0.6, 1)
    fs:SetJustifyH("RIGHT")
    ns.Render.Font(fs, "Pinline600", 13)
    T.eq(setFont, 0, "no SetFont once a family exists")
    T.eq(given, made[1], "the family is set")
    local r, g, b = fs:GetTextColor()
    T.eq(math.floor(g * 10 + 0.5), 4, "color kept")
    T.eq(fs:GetJustifyH(), "RIGHT", "justify kept")
    ns.Render.Font(fs, "Pinline600", 13)
    T.eq(#made, 1, "one family per file, size and outline")
    ns.Render.Font(fs, "Pinline600", 13, { outline = "OUTLINE" })
    T.eq(#made, 2, "outline makes its own family")
    local m = made[1].members
    T.eq(m[1].alphabet, "roman")
    T.eq(m[1].file, ns.Media.Fonts.Pinline600, "Comic Page draws Latin")
    T.eq(m[2].file, ns.Media.ALPHABET_FONTS.russian, "Comic Page has no Cyrillic: the game's font draws it")
    local sx, sy, sa
    fs.SetShadowOffset = function(_, x, y) sx, sy = x, y end
    fs.SetShadowColor = function(_, _, _, _, a) sa = a end
    ns.Render.Font(fs, "Pinline600", 13, { shadow = true })
    T.truthy(sx > 0 and sy < 0 and sa > 0, "shadow on when asked")
    ns.Render.Font(fs, "Pinline600", 13, { shadow = false })
    T.eq(sa, 0, "shadow off when asked")
    _G.CreateFontFamily = nil
end)

T.test("fonts: a Russian, Korean or Chinese name in any face of ours is in the game's letters, and the text keeps its color and shadow", function()
    local _, ns = load()
    local made = {}
    _G.CreateFontFamily = function(_, m) made[#made + 1] = { members = m } return made[#made] end
    for key, file in pairs(ns.Media.Fonts) do
        local fs = UIParent:CreateFontString()
        fs:SetTextColor(0.2, 0.4, 0.6, 1)
        fs:SetShadowColor(0, 0, 0, 0.7)
        ns.Render.Face(fs, file, 14)
        local by = {}
        for _, m in ipairs(fs:GetFontObject().members) do by[m.alphabet] = m.file end
        T.eq(by.roman, file, key)
        if not ns.Media.CYRILLIC[file] then T.eq(by.russian, "Fonts\\FRIZQT___CYR.TTF", key) end
        T.eq(by.korean, "Fonts\\2002.ttf", key)
        T.eq(by.simplifiedchinese, "Fonts\\ARKai_T.ttf", key)
        T.eq(by.traditionalchinese, "Fonts\\blei00d.TTF", key)
        T.near(select(2, fs:GetTextColor()), 0.4, 0.001, key)
        T.near(fs.__shadowColor[4], 0.7, 0.001, key)
    end
    _G.CreateFontFamily = nil
end)

T.test("fonts: a face with Cyrillic draws Russian itself", function()
    local _, ns = load()
    local members
    _G.CreateFontFamily = function(_, m) members = m return {} end
    ns.Render.Family("Fonts/FRIZQT___CYR.TTF", 12, "")
    T.eq(members[2].file, "Fonts/FRIZQT___CYR.TTF")
    ns.Render.Family(ns.Media.Fonts.BalsamiqSans700Italic, 12, "")
    T.eq(members[2].file, ns.Media.Fonts.BalsamiqSans700Italic, "the speech bubbles' letters have it")
    _G.CreateFontFamily = nil
end)

-- == Fonts: Daylight UI's game text pass ==

-- A client font object: GetFont and SetFont as the client's Font. Each SetFont is logged
-- with ours = true when a PenUltimate UI file made the call.
local function clientFont(log, face, size, flags)
    local f = { face = face, size = size, flags = flags }
    function f:GetFont() return self.face, self.size, self.flags end
    function f:SetFont(a, b, c)
        self.face, self.size, self.flags = a, b, c
        local ours = false
        for level = 2, 60 do
            local info = debug.getinfo(level, "S")
            if not info then break end
            if H.IsPluginFile(info.source) then ours = true break end
        end
        log[#log + 1] = { font = self, ours = ours }
    end
    function f:SetShadowOffset(x, y) self.shadow = { x, y } end
    function f:SetShadowColor() end
    function f:SetTextColor() end
    return f
end

-- The client's named fonts: one game font, and every family CreateFontFamily makes, listed
-- by GetFonts and set as a global. A family needs all five members, as in the client. With
-- reuse, a name an earlier load made hands back that load's object unchanged.
local function fontClient(reuse)
    local c = { log = {}, names = {}, objects = {}, reuse = reuse }
    function c.install()
        _G.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
        c.game = c.game or clientFont(c.log, "Fonts\\FRIZQT__.TTF", 12, "OUTLINE")
        _G.GameFontNormal = c.game
        _G.GetFonts = function()
            local out = { "GameFontNormal" }
            for _, n in ipairs(c.names) do out[#out + 1] = n end
            return out
        end
        _G.CreateFontFamily = function(name, list)
            if #list ~= 5 then error("unexpected number of member fonts") end
            local old = c.objects[name]
            if old and c.reuse then return old end
            local members = {}
            for _, m in ipairs(list) do members[m.alphabet] = clientFont(c.log, m.file, m.height, m.flags) end
            local fam = clientFont(c.log, members.roman.face, members.roman.size, members.roman.flags)
            function fam:GetFontObjectForAlphabet(a) return members[a] end
            fam.members = members
            if not old then c.names[#c.names + 1] = name end
            c.objects[name] = fam
            _G[name] = fam
            return fam
        end
        for name, fam in pairs(c.objects) do _G[name] = fam end
    end
    function c.uninstall()
        _G.STANDARD_TEXT_FONT, _G.GameFontNormal, _G.GetFonts, _G.CreateFontFamily = nil, nil, nil, nil
        for name in pairs(c.objects) do _G[name] = nil end
    end
    -- SetFont calls on fam or its members since the log was last cleared, by PenUltimate UI or not.
    function c.sets(fam, ours)
        local n = 0
        for _, e in ipairs(c.log) do
            local hit = e.font == fam
            for _, m in pairs(fam.members or {}) do hit = hit or e.font == m end
            if hit and (ours == nil or e.ours == ours) then n = n + 1 end
        end
        return n
    end
    return c
end

-- Saves Daylight UI's game text on, with Fira Sans (it has Cyrillic, so the pass also takes
-- Russian members), then returns a /reload that stops before PLAYER_LOGIN.
local function gameTextSaved(c)
    local DUI = stub.LoadPlugin({ module = true, before = c.install })
    DUI:Set("general", "font", "fira")
    DUI:Set("general", "gameText", true)
    local sv = DaylightUIDB
    return function()
        return stub.LoadPlugin({ module = true, login = false,
            before = function() c.install(); DaylightUIDB = sv end })
    end
end

local function login(DUI)
    stub.FireEvent("PLAYER_LOGIN")
    if DUI.Fade then DUI.Fade.SkipIntro() end
end

local function holds(font, file, size, flags, what)
    T.eq(font.face, file, what .. ": file")
    T.near(font.size, size, 1e-6, what .. ": height")
    T.eq(font.flags, flags, what .. ": flags")
end

T.test("fonts: families made before Daylight UI's game text pass get their own faces back at Login", function()
    local c = fontClient(false)
    local reload = gameTextSaved(c)
    local DUI, ns = reload()
    local Media = ns.Media
    local page = Media.Fonts.Pinline600
    local fam = ns.Render.Family(page, 13.333, "OUTLINE")
    local tab = ns.Render.Family(Media.Fonts.Pinline450Tabular, 9.167, "")
    local own = DUI.Style.FontFamily(DUI.Style.FONTS.barlow.file, 12, "")
    local ownFace = own.members.roman.face
    login(DUI)
    local fira = DUI.Style.FONTS.fira.file
    T.eq(c.game.face, fira, "the pass ran: the game's font took Daylight UI's face")
    T.eq(c.game.size, 12, "at its own height")

    holds(fam.members.roman, page, 13.333, "OUTLINE", "roman member")
    holds(fam.members.russian, Media.ALPHABET_FONTS.russian, 13.333, "OUTLINE", "Russian member keeps the game's Cyrillic")
    for _, a in ipairs({ "korean", "simplifiedchinese", "traditionalchinese" }) do
        holds(fam.members[a], Media.ALPHABET_FONTS[a], 13.333, "OUTLINE", a .. " member")
    end
    holds(fam, page, 13.333, "OUTLINE", "the family's own font")
    holds(tab.members.roman, Media.Fonts.Pinline450Tabular, 9.167, "", "tabular numbers keep their file")

    T.eq(c.sets(c.game, true), 0, "no PenUltimate UI call reaches the game's font")
    T.eq(c.sets(own, true), 0, "no PenUltimate UI call reaches Daylight UI's family")
    T.eq(own.members.roman.face, ownFace, "Daylight UI's family keeps its face")

    -- Bounded: restoring again sets nothing, and no ticker or per-frame driver is added.
    local tickers, drivers = #stub.tickers, H.PluginDriverCount()
    c.log = {}
    T.eq(ns.Render.RestoreFamilies(), 0, "nothing left to restore")
    T.eq(#c.log, 0, "no SetFont when nothing differs")
    T.eq(#stub.tickers, tickers, "no ticker")
    T.eq(H.PluginDriverCount(), drivers, "no per-frame driver")
    c.uninstall()
end)

T.test("fonts: a family made after the pass is never rewritten, and nothing in the session repeats the pass", function()
    local c = fontClient(false)
    local reload = gameTextSaved(c)
    local DUI, ns = reload()
    local early = ns.Render.Family(ns.Media.Fonts.Pinline600, 13.333, "")
    login(DUI)
    c.log = {}
    local later = ns.Render.Family(ns.Media.Fonts.Pinline450, 13.333, "")
    T.eq(c.sets(later), 0, "a fresh family is read, not set")
    local f = CreateFrame("Frame", nil, UIParent)
    ns.Render.Font(ns.Render.Text(f), "Pinline450", 16)
    T.eq(#c.log, 0, "assigning families sets no font")

    -- Every session action that reaches GameFonts: the pass again (guarded), a repaint
    -- (GameFonts.Apply), the game text option, the Appearance font.
    DUI.GameFonts.ApplyGameText()
    DUI.Fire("RepaintCore")
    DUI:Set("general", "gameText", false)
    DUI:Set("general", "font", "barlow")
    DUI:Set("general", "gameText", true)
    stub.RunTimers()
    T.eq(c.sets(early), 0, "the early family is not changed again")
    T.eq(c.sets(later), 0, "nor the later one")
    T.eq(early.members.roman.face, ns.Media.Fonts.Pinline600)
    c.uninstall()
end)

T.test("fonts: a family name an earlier load made is corrected to what this load asks for", function()
    local c = fontClient(true)
    local reload = gameTextSaved(c)
    local DUI, ns = reload()
    local first = ns.Render.Family(ns.Media.Fonts.Pinline600, 13.333, "OUTLINE")
    login(DUI)
    DUI, ns = reload()
    local again = ns.Render.Family(ns.Media.Fonts.Pinline450, 16, "")
    T.eq(again, first, "the client handed the earlier load's object back")
    holds(again.members.roman, ns.Media.Fonts.Pinline450, 16, "", "roman member")
    holds(again.members.russian, ns.Media.ALPHABET_FONTS.russian, 16, "", "Russian member")
    holds(again, ns.Media.Fonts.Pinline450, 16, "", "the family's own font")
    login(DUI)
    holds(again.members.roman, ns.Media.Fonts.Pinline450, 16, "", "and after this load's pass")
    c.uninstall()
end)
