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
    return "Interface\\AddOns\\PenUltimateUI\\Media\\PortraitIcons\\" .. (collection or ns.DEFAULTS.portraits.collection) .. "\\" .. token .. "-" .. n .. ".tga"
end

-- Whether badge shows the symbol of token (of its spec when given) at the size it is drawn.
local function symbol(ns, badge, token, size, spec)
    local file, l, r, t, b = ns.Media.ClassSymbol(token, size, spec)
    T.eq(badge:GetTexture(), file)
    T.eq(table.concat({ badge:GetTexCoord() }, " "), table.concat({ l, r, t, b }, " "))
end

local function nameX(r) return (select(4, r.name:GetPoint(1))) end

T.test("meter icons: each row has its class's symbol, and the bar does not move", function()
    local ns, fx, p = world()
    local r = p.rows[2]
    T.truthy(r.badge and r.badge:IsShown(), "an icon")
    symbol(ns, r.badge, "PRIEST", p.o.badge.size)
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
    local asked, find = 0, ns.Media.ClassSymbol
    ns.Media.ClassSymbol = function(token, ...) if token then asked = asked + 1 end return find(token, ...) end
    for _ = 1, 8 do ns.Meter.Refresh() end
    ns.Media.ClassSymbol = find
    T.eq(asked, 0, "nothing looked up again")
    fx.done()
end)

T.test("meter icons: a row turns to its player's spec once that is known, and back when another player takes it", function()
    local rows = { { rank = 1, name = "Kael", class = "MAGE", guid = "Player-1-A", amount = 9 }, { rank = 2, name = "Mira", class = "MAGE", guid = "Player-1-B", amount = 5 } }
    local ns, fx, p = world({ rows = rows })
    local r, size, tree = p.rows[1], p.o.badge.size, nil
    symbol(ns, r.badge, "MAGE", size)
    ns.Daylight.TopTree = function(who) return who == "Player-1-A" and tree or nil end
    tree = 3
    ns.Meter.Refresh()
    symbol(ns, r.badge, "MAGE", size, 64)
    symbol(ns, p.rows[2].badge, "MAGE", size)
    rows[1], rows[2] = rows[2], rows[1]
    ns.Meter.Refresh()
    symbol(ns, r.badge, "MAGE", size)
    symbol(ns, p.rows[2].badge, "MAGE", size, 64)
    fx.done()
end)

-- A fight whose rows the game hides, in a party of others { class, tree }: Daylight UI's guid for a row is a guess.
local function fight(rows, others, mode)
    local real = {}
    local function put(name, fn) real[name] = rawget(_G, name) or false; rawset(_G, name, fn) end
    local trees = {}
    for i, o in ipairs(others) do trees["Player-1-" .. i] = o[2] end
    local function mate(unit) return others[tonumber(tostring(unit):match("^party(%d)$"))] end
    put("IsInRaid", function() return false end)
    put("GetNumSubgroupMembers", function() return #others end)
    put("UnitGUID", function(unit) return unit == "player" and "Player-1-Me" or mate(unit) and "Player-1-" .. unit:sub(6) or nil end)
    put("UnitClass", function(unit) local o = mate(unit) if o then return o[1], o[1] end return "Mage", "MAGE" end)
    for i, r in ipairs(rows) do r.rank, r.amount, r.name = i, 100 - i, r.isMine and "Me" or S("Name" .. i) end
    local ns, fx, p = world({ rows = rows })
    if mode then ns.Daylight.Meter.Mode = function() return mode end; ns.Meter.Mode = ns.Daylight.Meter.Mode end
    ns.Daylight.TopTree = function(who) if who == "player" then return 1 end return trees[who] end
    ns.Meter.Refresh()
    return ns, p, trees, function()
        fx.done()
        for name, fn in pairs(real) do rawset(_G, name, fn or nil) end
    end
end

-- The specs rows 1 to #want show; false for the class's symbol.
local function shows(ns, p, class, want)
    for i, spec in ipairs(want) do symbol(ns, p.rows[i].badge, class, p.o.badge.size, spec or nil) end
end

T.test("meter icons in a fight: rows show the spec all of that class in the group have, and yours is your own", function()
    local ns, p, trees, done = fight({ { class = "MAGE", guid = "Player-1-1" }, { class = "MAGE" }, { class = "MAGE", isMine = true } },
        { { "MAGE", 3 }, { "MAGE", 3 }, { "PRIEST" } })
    shows(ns, p, "MAGE", { 64, 64, 62 })
    trees["Player-1-2"] = 2
    ns.Meter.Refresh()
    shows(ns, p, "MAGE", { false, false, 62 })
    trees["Player-1-2"] = nil
    ns.Meter.Refresh()
    shows(ns, p, "MAGE", { false, false, 62 })
    done()
end)

T.test("meter icons in a fight: Daylight UI's guess at a row's player is not used", function()
    local ns, p, _, done = fight({ { class = "MAGE", guid = "Player-1-1" } }, { { "MAGE", 3 }, { "MAGE" } })
    shows(ns, p, "MAGE", { false })
    done()
end)

T.test("meter icons in a fight: someone outside the group, an enemy and a threat row keep the class", function()
    local ns, p, _, done = fight({ { class = "MAGE" }, { class = "MAGE" } }, { { "MAGE", 3 } })
    shows(ns, p, "MAGE", { false, false })
    done()
    ns, p, _, done = fight({ { class = "MAGE" }, { class = "MAGE" } }, { { "MAGE", 3 } }, "deaths")
    shows(ns, p, "MAGE", { 64, 64 })
    done()
    for _, mode in ipairs({ "enemy", "threat" }) do
        ns, p, _, done = fight({ { class = "MAGE" } }, { { "MAGE", 3 } }, mode)
        shows(ns, p, "MAGE", { false })
        done()
    end
    ns, p, _, done = fight({ { class = "MAGE" } }, {})
    shows(ns, p, "MAGE", { false })
    done()
end)

T.test("meter icons in a fight: a group read before the raid hides it still counts, and one never read does not", function()
    local ns, p, _, done = fight({ { class = "MAGE" } }, { { "MAGE", 3 } })
    shows(ns, p, "MAGE", { 64 })
    local guid = UnitGUID
    rawset(_G, "UnitGUID", function(unit) return S(guid(unit)) end)
    ns.Meter.Refresh()
    shows(ns, p, "MAGE", { 64 })
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    ns.Meter.Refresh()
    shows(ns, p, "MAGE", { false })
    done()
end)

T.test("meter icons in a fight: the group's reads never use a secret", function()
    T.eq(table.concat(require("secret_scan").run("specs"), "\n"), "")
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
                local path = M.PortraitIcon(c, token, n):gsub("^Interface\\AddOns\\PenUltimateUI\\", stub.PLUGIN_DIR):gsub("\\", "/")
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
        local free = Px(p.w) - Px(p.closeCtl.rect.edge + p.closeCtl.rect.w + 2 * p.o.pad) - p.title:GetStringWidth()
        if b.clock:IsShown() then
            shown = true
            T.truthy(b:GetWidth() <= free, "clear of the title at " .. w)
        else
            hidden = true
            T.eq(b:GetWidth(), b.text:GetStringWidth(), "the label alone at " .. w)
        end
        T.near(-select(4, b:GetPoint(1)), Px(p.closeCtl.rect.edge + p.closeCtl.rect.w + p.o.pad), 1e-6, "the button ends before the close")
    end
    T.truthy(shown and hidden, "both happen")
    fx.done()
end)

T.test("meter clock: a secret length is never read and shows nothing", function()
    Trap.with({ "Meter/Meter.lua", "Look/Panel.lua", "Daylight.lua" }, function()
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
    symbol(ns, sp.rows[1].badge, ns.WorkspacePreview.Me().token, sp.o.badge.size)
    T.eq(sp.fightButton.clock:GetText(), "10:04")
    ns.Meter.Set("main", "icon.size", 0.5)
    ns.Meter.Set("main", "clock.on", false)
    ns.Workspace.Refresh()
    T.eq(sp.o.badge.size, math.floor(sp.o.rowHeight * 0.5 + 0.5))
    T.falsy(sp.fightButton.clock:IsShown())
    ns.Workspace.Close()
    fx.done()
end)
