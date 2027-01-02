-- The color presets (Study 092; Style.SHADES, Style.PRESETS): one pick, preview and put back for the settings and the first-time setup.
--
--   Palette.Choices()     { { id, name, tooltip } }, the default first
--   Palette.Chosen()      the preset picked, or the default
--   Palette.Preview(id)   shows preset id and saves nothing
--   Palette.Back()        ends a preview: the player's own colors again
--   Palette.Choose(id)    picks preset id, and drops the player's own values on the Colors page
--
-- A preset is no copy of settings: it is what a setting of that page is while the player has set none. So a color a player picked before
-- there were presets stays, and one they reset takes the preset's.
--
-- The colors reach the screen in two ways, both from Sync. A color of Style's own (Style.COMIC.gold) is changed in its table, so whatever
-- draws with it draws the present one. A setting's default is a copy, so what reads a setting asks Palette.Of for the present color of one
-- that is at its default. Nothing is saved from either.

local _, ns = ...
if not ns.ready then return end

local Links, Style = ns.Links, ns.Style

local Palette = {}
ns.Palette = Palette

local secret = rawget(_G, "issecretvalue") or function() return false end
local INK, WHITE, PICK = Style.COMIC.ink, Style.COMIC.white, "color.preset"

local PRESET = {}
for _, p in ipairs(Style.PRESETS) do PRESET[p[1]] = p end

local trying                                        -- the preset previewed, or nil

-- == Which preset ==

function Palette.Choices()
    local out = {}
    for i, p in ipairs(Style.PRESETS) do out[i] = { p[1], p[2], p[3] } end
    return out
end

function Palette.Chosen() return Links.Stored(PICK) or Style.PRESETS[1][1] end

-- Whether global key g is one a preset can set.
function Palette.Holds(g) return g ~= PICK and Links.GLOBAL[g] ~= nil and Links.GLOBAL[g].palette == true end

-- The present preset's own value of global key g, or nil.
function Palette.Given(g) return PRESET[trying or Palette.Chosen()][4][g] end

-- The value of global key g on screen.
local function value(g)
    if not trying then return Links.Global(g) end
    local v = Palette.Given(g)
    if v == nil then return Links.GLOBAL[g].default end
    return v
end

-- == The shades ==
--
-- A shade is a set of today's colors that change together: a palette color, its dark half, the one under the pointer, or its strays.
-- to is the color they are now, nil: as they are written.

local shades, byColor = {}, {}

local function packed(c)
    local r, g, b = c[1], c[2], c[3]
    if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" or secret(r) or secret(g) or secret(b) then return nil end
    return math.floor(r * 255 + 0.5) * 65536 + math.floor(g * 255 + 0.5) * 256 + math.floor(b * 255 + 0.5)
end

local function shade(g, hexes, make, stray)
    if not hexes then return end
    local s = { g = g, make = make, stray = stray, tables = {} }
    shades[#shades + 1] = s
    for _, h in ipairs(hexes) do byColor[tonumber(h, 16)] = s end
end

for _, p in ipairs(Style.SHADES) do
    shade(p[1], p[4])
    shade(p[1], p.deep, function(c) return { c[1] * Style.PRESET.deep, c[2] * Style.PRESET.deep, c[3] * Style.PRESET.deep } end)
    shade(p[1], p.lit, function(c) return Style.Mix(c, WHITE, Style.PRESET.lit) end)
    shade(p[1], p.stray, nil, true)
end

local mine                                          -- a color table of Style's own -> its shade

-- Finds Style's own tables of each shade, once and before any is changed. A class's colors are in no shade.
local function collect()
    mine = {}
    local seen = { [Style.M028.classes] = true, [Style.SHADES] = true, [Style.PRESETS] = true }
    local function walk(t)
        if seen[t] then return end
        seen[t] = true
        local s = #t == 3 and byColor[packed(t) or -1]
        if s then
            mine[t] = s
            s.tables[#s.tables + 1] = { t = t, was = { t[1], t[2], t[3] } }
            return
        end
        for _, v in pairs(t) do if type(v) == "table" then walk(v) end end
    end
    for _, pair in pairs(Style.M028.classes) do
        seen[pair] = true
        for _, c in pairs(pair) do if type(c) == "table" then seen[c] = true end end
    end
    walk(Style)
end

-- The shade of color table c, a default or one of Style's own, or false. Found once for each table: a drag asks for hundreds a frame.
-- colorOf is the color of each that has one.
local shadeOf, colorOf = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local function find(c)
    local n = packed(c)
    local s = mine and mine[c] or byColor[n or -1] or false
    shadeOf[c], colorOf[c] = s, n
    return s
end

-- The present color of c, the default of a setting: its shade's, or c itself.
function Palette.Of(c)
    if type(c) ~= "table" then return c end
    local s = shadeOf[c]
    if s == nil then s = find(c) end
    return s and s.to or c
end

-- The present color of v, which the setting whose default is default reads: v itself once the player set it.
function Palette.Read(v, default)
    if type(default) ~= "table" or type(v) ~= "table" then return v end
    local s = shadeOf[default]
    if s == nil then s = find(default) end
    local to = s and s.to
    if not to or secret(v) or packed(v) ~= colorOf[default] then return v end
    return to
end

-- == The parts ==

local known                                         -- the player's class, once the client has given it: it can hide it later
local function class()
    local _, token = UnitClass("player")
    if not secret(token) then known = token or known end
    return known and Style.MaterialPair("class", known)
end

-- A part's color by its settings <part>.source, .color and .opacity: { color, alpha }, or nil while it is plain or at no opacity.
local function part(name, pick)
    local from, alpha = value(name .. ".source"), value(name .. ".opacity")
    if from == "none" or alpha <= 0 then return nil end
    local pair = from == "class" and class()
    if from == "class" and not pair then return nil end
    return { color = pair and pick(pair) or value(name .. ".color"), alpha = alpha, pair = pair or nil }
end

-- Style.TitleBar: a title bar { color, alpha, dots = { color, alpha } }. Style.BoxHead: a box's header { color, alpha, text }. Style.Foot:
-- the darker band along a bar { color, alpha, size }. Each is false while there is none.
local function parts()
    local P = Style.PRESET
    local bar = part("bar", function(pair) return Style.Sink(pair[2], P.bar) end)
    if bar then
        local own = Links.Stored("bar.dotsColor")
        local dots = not trying and own or bar.pair and Style.Sink(bar.pair[2], P.dots) or Style.Mix(bar.color, WHITE, P.lit)
        bar.dots = { color = dots, alpha = value("bar.dots") }
    end
    local box = part("box", function(pair) return pair[1] end)
    if box then box.text = Style.Letters(box.color) end
    local alpha, size = value("foot.opacity"), value("foot.size")
    return bar, box, alpha > 0 and size > 0 and { color = value("foot.color"), alpha = alpha, size = size } or nil
end

-- The dots' color while the player picked none, for their row: as the settings are now, before they are drawn.
function Palette.Dots()
    local bar = parts()
    return bar and bar.dots.color or Style.PRESET.custom
end

-- == Putting them on screen ==

local last

local function signature(list)
    local out = {}
    for i, v in ipairs(list) do out[i] = type(v) == "table" and packed(v) or tostring(v) end
    return table.concat(out, ":")
end

-- Reads the settings and brings every color to them. True when one changed. Draws nothing.
function Palette.Sync()
    if not mine then collect() end
    local now = {}
    for _, s in ipairs(shades) do
        local c = value(s.g)
        local set = s.stray and Palette.Given(s.g) ~= nil or not s.stray and packed(c) ~= packed(Links.GLOBAL[s.g].default)
        now[#now + 1] = set and (s.make and s.make(c) or { c[1], c[2], c[3] }) or false
    end
    local bar, box, foot = parts()
    local key = signature(now) .. "|" .. (bar and signature({ bar.color, bar.alpha, bar.dots.color, bar.dots.alpha }) or "")
        .. "|" .. (box and signature({ box.color, box.alpha }) or "") .. "|" .. (foot and signature({ foot.color, foot.alpha, foot.size }) or "")
    if key == last then return false end
    last = key
    Style.TitleBar, Style.BoxHead, Style.Foot = bar or false, box or false, foot or false
    for i, s in ipairs(shades) do
        s.to = now[i] or nil
        for _, e in ipairs(s.tables) do
            local c = s.to or e.was
            e.t[1], e.t[2], e.t[3] = c[1], c[2], c[3]
        end
    end
    return true
end

local due
local owed = false       -- the colors changed since the rest of PenUltimate UI was last drawn

-- Brings the colors to their settings and draws the settings window in them. True when it did.
local function show()
    if not Palette.Sync() then return false end
    owed = true
    Links.Recolored()
    if ns.Workspace then ns.Workspace.Refresh() end
    return true
end

-- Draws everything of PenUltimate UI's in the colors as they are now, if any changed: the settings window at once and the rest on the next frame,
-- or all of it at the end of a fight. A color dragged in the picker draws the rest at most every WAIT seconds. True when the settings window
-- is drawn.
local WAIT = 0.1
function Palette.Changed()
    local drawn = not InCombatLockdown() and show()
    if due then return drawn end
    due = true
    C_Timer.After(ns.Controls and ns.Controls.Dragging() and WAIT or 0, function()
        due = nil
        ns.Daylight.AfterCombat(Palette.Draw, "palette")
    end)
    return drawn
end

function Palette.Draw()
    show()
    if not owed then return end
    owed = false
    ns.ApplyAll()
end

function Palette.Preview(id)
    if not PRESET[id] or trying == id then return end
    trying = id
    Palette.Changed()
end

function Palette.Back()
    if not trying then return end
    trying = nil
    Palette.Changed()
end

-- True once it is saved.
function Palette.Choose(id)
    if not PRESET[id] or not Links.SetGlobal(PICK, id) then return false end
    for g in pairs(Links.GLOBAL) do if Palette.Holds(g) then Links.SetGlobal(g, nil) end end
    trying = nil
    Palette.Changed()
    return true
end
