local stub = require("stub")
local W = require("meter_world")
local Trap = require("secret_trap")
require("former_look").Use()
local T = rawget(_G, "T")

-- Class icons on the meter's rows and the fight clock in its header (docs/tasks/meter-rows.yaml).

local S = stub.Secret

-- A meter on w px with Daylight UI's fight clocks: o.rows, o.settings, o.w, o.game (the game's clock by
-- session kind), o.length (the fight list's).
local function world(o)
    o = o or {}
    local ns, fx = W.load({ rows = o.rows or W.ROWS, settings = o.settings })
    fx.game, fx.length = o.game or { current = 65, overall = 754 }, o.length
    fx.view.SessionType = function() return fx.settings["meter.session"] or "current" end
    fx.view.FightTitle = function() return "Boar", fx.length end
    local real = rawget(_G, "C_DamageMeter")
    rawset(_G, "C_DamageMeter", { GetSessionDurationSeconds = function(kind) return fx.game[kind] end })
    fx.done = function() rawset(_G, "C_DamageMeter", real) end
    ns.Meter.Apply()
    if o.w then ns.Meter.Set("main", "w", o.w) end
    return ns, fx, ns.Meter.Panel("main")
end

-- The file of a class's portrait n px high in collection (the shipped one when nil).
local function art(ns, token, n, collection)
    return "Interface\\AddOns\\PinnoUI\\Media\\PortraitIcons\\" .. (collection or ns.DEFAULTS.portraits.collection) .. "\\" .. token .. "-" .. n .. ".tga"
end

local function nameX(r) return (select(4, r.name:GetPoint(1))) end

T.test("meter icons: each row has its class's PinnoUI portrait with the portraits off, and the bar does not move", function()
    local ns, fx, p = world()
    local r = p.rows[2]
    T.truthy(r.badge and r.badge:IsShown(), "an icon")
    T.falsy(ns.IsOn("portraits.enabled"))
    T.eq(r.badge:GetTexture(), art(ns, "PRIEST", 32))
    T.eq(table.concat({ r.badge:GetTexCoord() }, " "), "0 1 0 1", "the whole picture")
    local with, _, _, _, x = nameX(r), r.bar:GetPoint(1)
    local w = r.bar:GetWidth()
    fx.settings["meter.icons"] = "none"
    DaylightUI.Fire("SettingChanged", "InfoPanel", "meter.icons", "none")
    T.falsy(r.badge:IsShown(), "Daylight UI's setting turns them off")
    T.truthy(nameX(r) < with, "the name takes the room back")
    T.eq(r.bar:GetWidth(), w, "the bar keeps its width")
    T.eq(select(4, r.bar:GetPoint(1)), x, "and its place")
    fx.done()
end)

T.test("meter icons: size, gap and opacity are the player's, times Overall", function()
    local ns, fx, p = world()
    local h = p.o.rowHeight
    T.eq(p.o.badge.size, h, "as tall as the row")
    ns.Meter.Set("main", "icon.size", 0.5)
    ns.Meter.Set("main", "icon.gap", 9)
    ns.Meter.Set("main", "icon.alpha", 0.5)
    ns.Meter.Set("main", "overall", 0.5)
    local r = p.rows[1]
    T.eq(p.o.badge.size, math.floor(h * 0.5 + 0.5))
    T.eq(p.o.badge.gap, ns.Layout.Px(9, ns.Layout.Scale(p.frame)))
    T.eq(r.badge:GetAlpha(), 0.25)
    ns.Meter.Set("main", "icon.size", 1)
    ns.Meter.Set("main", "rowStyle", "thin")
    T.eq(p.o.badge.size, p.o.trackTop, "above Thin Track's track")
    fx.done()
end)

T.test("meter icons: a row with no class or a secret one keeps the room; the art is looked up once per class", function()
    local ns, fx, p = world({ rows = { { rank = 1, name = "Kael", class = "MAGE", amount = 9 }, { rank = 2, name = "Boar", amount = 5 },
        { rank = 3, name = "Mira", class = S("PRIEST"), amount = 3 } } })
    T.falsy(p.rows[2].badge:IsShown())
    T.falsy(p.rows[3].badge:IsShown())
    T.eq(nameX(p.rows[2]), nameX(p.rows[1]), "names line up")
    local asked, find = 0, ns.Media.PortraitIcon
    ns.Media.PortraitIcon = function(c, token, px) if token then asked = asked + 1 end return find(c, token, px) end
    for _ = 1, 8 do ns.Meter.Refresh() end
    ns.Media.PortraitIcon = find
    T.eq(asked, 0, "nothing looked up again")
    fx.done()
end)

T.test("meter icons: the Portraits page's Art style reaches every row and the sample at once", function()
    local ns, fx, p = world()
    ns.mod.db.portraits.collection = "Halftone"
    ns.mod:OnSettingChanged("portraits.collection")
    T.eq(p.rows[2].badge:GetTexture(), art(ns, "PRIEST", 32, "Halftone"))
    ns.Workspace.Open("meters")
    T.eq(ns.WorkspaceMeter.Specimen().rows[1].badge:GetTexture(), art(ns, "DRUID", 32, "Halftone"))
    ns.Workspace.Close()
    fx.done()
end)

T.test("meter icons: a file no smaller than the icon is drawn, so it stays sharp, and every file ships", function()
    local ns, fx = world()
    local M = ns.Media
    T.eq(M.PortraitIcon("CelInk", "MAGE", 12), art(ns, "MAGE", 32, "CelInk"))
    T.eq(M.PortraitIcon("CelInk", "MAGE", 32), art(ns, "MAGE", 32, "CelInk"))
    T.eq(M.PortraitIcon("CelInk", "MAGE", 33), art(ns, "MAGE", 64, "CelInk"))
    T.eq(M.PortraitIcon("CelInk", "MAGE", 65), art(ns, "MAGE", 128, "CelInk"))
    T.eq(M.PortraitIcon("CelInk", "MAGE", 129), M.Portrait("CelInk", "MAGE"))
    T.isnil(M.PortraitIcon("CelInk", "MONK", 16))
    T.isnil(M.PortraitIcon("CelInk", S("MAGE"), 16))
    for _, c in ipairs(M.PORTRAIT_COLLECTIONS) do
        for _, token in ipairs(M.PORTRAIT_CLASSES) do
            for _, n in ipairs(M.PORTRAIT_ICONS) do
                local path = M.PortraitIcon(c, token, n):gsub("^Interface\\AddOns\\PinnoUI\\", stub.PLUGIN_DIR):gsub("\\", "/")
                local fh = io.open(path, "rb")
                T.truthy(fh, path)
                T.eq(fh:seek("end"), 18 + 4 * n * n, path)
                fh:close()
            end
        end
    end
    fx.done()
end)

T.test("meter clock: the running, the overall and the chosen fight by Daylight UI's rule", function()
    local ns, fx, p = world({ w = 600 })
    local c = p.fightButton.clock
    T.truthy(c:IsShown())
    T.eq(c:GetText(), "1:05", "the game's clock")
    fx.settings["meter.session"] = "overall"
    ns.Meter.Refresh()
    T.eq(c:GetText(), "12:34")
    fx.view.fight, fx.length = 42, 12
    ns.Meter.Refresh()
    T.eq(c:GetText(), "0:12", "an earlier fight's own length, not the game's clock")
    fx.view.fight, fx.length, fx.game = nil, nil, {}
    ns.Meter.Refresh()
    T.falsy(c:IsShown(), "none known")
    fx.done()
end)

T.test("meter clock: its texts change once a second, not on every read", function()
    local ns, fx, p = world({ w = 600 })
    local b, n = p.fightButton, 0
    local set = b.clock.SetText
    b.clock.SetText = function(...) n = n + 1; return set(...) end
    for i = 0, 3 do fx.game.current = 66 + i / 4; ns.Meter.Refresh() end
    T.eq(b.clock:GetText(), "1:06")
    T.eq(n, 2, "one change: measured, then written")
    fx.done()
end)

T.test("meter clock: off by its switch, in the header's font, with its own color and opacity", function()
    local ns, fx, p = world({ w = 600 })
    local b = p.fightButton
    ns.Meter.Set("main", "titleSize", 14)
    ns.Meter.Set("main", "clock.color", { 0.2, 0.4, 0.6 })
    ns.Meter.Set("main", "clock.alpha", 0.5)
    local file, size = b.clock:GetFont()
    local titleFile, titleSize = p.title:GetFont()
    T.eq(file, titleFile)
    T.eq(size, titleSize)
    local r, g, bl, a = b.clock:GetTextColor()
    T.eq(("%.1f %.1f %.1f %.1f"):format(r, g, bl, a), "0.2 0.4 0.6 0.5")
    local wide = b:GetWidth()
    ns.Meter.Set("main", "clock.on", false)
    T.falsy(b.clock:IsShown())
    T.truthy(b:GetWidth() < wide, "its room goes with it")
    fx.done()
end)

T.test("meter clock: at every width the title, the fight label and the close keep their place", function()
    local ns, fx, p = world()
    local Px = function(n) return ns.Geometry.Px(p.frame, n) end
    local shown, hidden
    for w = 120, 600, 12 do
        ns.Meter.Set("main", "w", w)
        local b = p.fightButton
        local free = Px(p.w) - Px(3 * p.o.pad + p.closeCtl.rect.w) - p.title:GetStringWidth()
        if b.clock:IsShown() then
            shown = true
            T.truthy(b:GetWidth() <= free, "clear of the title at " .. w)
        else
            hidden = true
            T.eq(b:GetWidth(), b.text:GetStringWidth(), "the label alone at " .. w)
        end
        local _, rel = b:GetPoint(1)
        T.eq(rel, p.close, "the button ends at the close")
    end
    T.truthy(shown and hidden, "both happen")
    fx.done()
end)

T.test("meter clock: a secret length is never read and shows nothing", function()
    Trap.with({ "Meter.lua", "Panel.lua", "Daylight.lua" }, function()
        local _, fx, p = world({ w = 600, game = { current = S(65) } })
        T.falsy(p.fightButton.clock:IsShown())
        fx.done()
    end)
    T.eq(table.concat(Trap.raised, "\n"), "", "secret reads")
end)

T.test("meter settings: the sample has the icons and the clock, by the live window's settings", function()
    local ns, fx = world()
    ns.Workspace.Open("meters")
    local sp = ns.WorkspaceMeter.Specimen()
    T.eq(sp.rows[1].badge:GetTexture(), art(ns, "DRUID", 32))
    T.eq(sp.fightButton.clock:GetText(), "10:04")
    ns.Meter.Set("main", "icon.size", 0.5)
    ns.Meter.Set("main", "clock.on", false)
    ns.Workspace.Refresh()
    T.eq(sp.o.badge.size, math.floor(sp.o.rowHeight * 0.5 + 0.5))
    T.falsy(sp.fightButton.clock:IsShown())
    ns.Workspace.Close()
    fx.done()
end)
