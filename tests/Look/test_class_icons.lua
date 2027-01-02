local stub = require("stub")
local PW = require("plates_world")
require("former_look").Use()

-- Daylight UI's class icons while PenUltimate UI is on (Daylight.HoldClassIcons; docs/tasks/lane-look-classicons.yaml): PenUltimate UI's
-- round portraits wherever Daylight UI asks for one, and the class's symbol on a friendly nameplate, with the player's picked
-- set kept.

local S = stub.Secret
local ROUND = "Interface\\AddOns\\PenUltimateUI\\Media\\PortraitIcons\\%s\\%s-round-%d.tga"

local function settle()
    for _ = 1, 4 do stub.RunTimers() end
end

local function art(ns, token, n, collection)
    return ROUND:format(collection or ns.DEFAULTS.portraits.collection, token, n)
end

-- Whether icon has token's symbol, and the px it is drawn high when it is drawn from the sheet of that size.
local function symbol(ns, icon, token, px)
    local file, l, r, t, b = ns.Media.ClassSymbol(token, px)
    T.eq(icon:GetTexture(), file, token)
    T.eq(table.concat({ icon:GetTexCoord() }, " "), table.concat({ l, r, t, b }, " "), token)
end

local function px(p) return math.floor(p.classIcon:GetHeight() * p:GetEffectiveScale() * select(2, GetPhysicalScreenSize()) / 768 + 0.5) end

local function coords(...) return table.concat({ ... }, " ") end

local function pick(ns, collection)
    ns.mod.db.portraits.collection = collection
    ns.mod:OnSettingChanged("portraits.collection")
    settle()
end

local function switch(ns, on)
    ns.Daylight.SetOwn("enabled", on)
    settle()
end

local FRIENDS = { nameplate1 = PW.friendPlayer("Navani", "PRIEST"), nameplate2 = PW.friendPlayer("Szeth", "ROGUE") }

FRIENDS.nameplate1.guid, FRIENDS.nameplate2.guid = "Player-1-N", "Player-1-S"

local function plates(o)
    local DUI, ns = PW.load({ module = true, friendly = true, on = false, units = o or FRIENDS })
    DUI:Set("Nameplates", "friendly.classIcon", "above")
    settle()
    return DUI, ns, PW.show("nameplate1"), PW.show("nameplate2")
end

T.test("class icons: a friendly plate has its class's symbol, 27 px high at the usual name size, with no halo", function()
    local _, ns, p, q = plates()
    T.truthy(p.classIconOn)
    T.eq(px(p), 27)
    symbol(ns, p.classIcon.icon, "PRIEST", 27)
    symbol(ns, q.classIcon.icon, "ROGUE", 27)
    T.falsy(p.classIcon.halo:IsShown())
end)

T.test("class icons: a plate's symbol fades in and out", function()
    local DUI, _, p = plates()
    local tick = function(s) stub.RunOnUpdate(DUI.Motion.Driver(), s) end
    local icon = p.classIcon
    T.eq(icon:GetAlpha(), 0, "not whole at once")
    tick(0.05)
    T.truthy(icon:GetAlpha() > 0 and icon:GetAlpha() < 1)
    tick(1)
    T.eq(icon:GetAlpha(), 1)
    DUI:Set("Nameplates", "friendly.classIcon", "none")
    settle()
    tick(0.05)
    T.truthy(icon:IsShown() and icon:GetAlpha() < 1, "still there as it goes")
    tick(1)
    T.falsy(icon:IsShown())
end)

T.test("class icons: the Art style leaves the symbols, and PenUltimate UI's switch gives Daylight UI's icon back whole", function()
    local DUI, ns, p = plates()
    pick(ns, "Halftone")
    symbol(ns, p.classIcon.icon, "PRIEST", 27)
    switch(ns, false)
    T.eq(p.classIcon.icon:GetTexture(), DUI.MEDIA .. "class\\priest.tga")
    T.eq(coords(p.classIcon.icon:GetTexCoord()), "0 1 0 1")
    T.eq(p.classIcon:GetHeight(), 17)
    T.truthy(p.classIcon.halo:IsShown())
    T.falsy(ns.Daylight.ClassIconsHeld())
    switch(ns, true)
    symbol(ns, p.classIcon.icon, "PRIEST", 27)
    T.falsy(p.classIcon.halo:IsShown())
end)

T.test("class icons: a symbol follows the name's size and a plate that grows", function()
    local DUI, ns, p = plates()
    DUI:Set("Nameplates", "friendly.nameSize", 18)
    settle()
    T.truthy(px(p) > 27)
    symbol(ns, p.classIcon.icon, "PRIEST", px(p))
    local was = px(p)
    DUI:Set("Nameplates", "scale", 1.25)
    settle()
    T.truthy(px(p) > was)
    symbol(ns, p.classIcon.icon, "PRIEST", px(p))
end)

T.test("class icons: a class with no art or a hidden one is left to Daylight UI", function()
    local DUI, ns = plates()
    T.eq((DUI.ClassIcon("MONK")), DUI.MEDIA .. "class\\monk.tga")
    T.isnil(ns.Media.RoundIcon("CelInk", S("MAGE"), 16))
    T.isnil(ns.Media.RoundIcon("CelInk", "MONK", 16))
    local _, _, p = plates({ nameplate1 = PW.friendPlayer("Navani", S("PRIEST")), nameplate2 = FRIENDS.nameplate2 })
    T.falsy(p.classIconOn, "no icon for a hidden class, as Daylight UI has it")
end)

T.test("class icons: the picked set stays, and the gallery and Daylight UI's own frames keep it", function()
    local DUI, ns = plates()
    DUI:Set("UnitFrames", "portraits.icons", "daylightbare")
    settle()
    T.eq((DUI.ClassIcon("MAGE")), art(ns, "MAGE", 64), "44 units at 1.2 px")
    local UF = DUI:GetModule("UnitFrames").ns.UF
    T.eq((UF.ClassIcon("MAGE", "daylight")), DUI.MEDIA .. "class\\mage.tga")
    switch(ns, false)
    T.eq((DUI.ClassIcon("MAGE")), DUI.MEDIA .. "class\\bare\\mage.tga")
    T.eq(DUI:Get("UnitFrames", "portraits.icons"), "daylightbare")
end)

T.test("class icons: without Daylight UI's unit frames there is one to ask, and none is left behind", function()
    local DUI, ns, p = plates()
    switch(ns, false)
    DUI.ClassIcon = nil
    switch(ns, true)
    symbol(ns, p.classIcon.icon, "PRIEST", 27)
    T.isnil((DUI.ClassIcon("MONK")))
    switch(ns, false)
    T.isnil(DUI.ClassIcon)
    T.eq(p.classIcon.icon:GetTexture(), DUI.MEDIA .. "class\\priest.tga")
end)

T.test("class icons: whispers, the meter's rows and the guild's list, each at its size", function()
    local DUI, ns = stub.LoadPlugin({ module = true, chat = true, infopanel = true })
    settle()
    local Thread, Rows = DUI:GetModule("Chat").ns.Thread, DUI:GetModule("InfoPanel").ns.Rows
    T.eq(coords(Thread.ClassIcon("MAGE")), art(ns, "MAGE", 64) .. " 0 1 0 1", "a tile and the whispers list")
    T.eq(coords(Rows.ClassIcon("MAGE")), coords(ns.Media.ClassSymbol("MAGE", 26)), "a small row")
    T.eq((DUI.Style.ClassIcon("MAGE")), (ns.Media.ClassSymbol("MAGE", 26)), "the guild's list has the class symbols")
    local Talk = DUI:GetModule("Chat").ns.Talk
    local get = Talk.Get
    Talk.Get = function() return { key = "a", name = "Navani", class = "PRIEST", msgs = {} } end
    local t = Thread.New(CreateFrame("Frame", nil, UIParent))
    t.c = "a"
    Thread.Head(t)
    Talk.Get = get
    T.eq(t.portrait:GetTexture(), art(ns, "PRIEST", 64))
    T.eq(coords(t.portrait:GetTexCoord()), "0 1 0 1")
end)

T.test("class icons: the bank and alts window and an open spellbook, at once with the Art style and with PenUltimate UI", function()
    local DUI, ns = stub.LoadPlugin({ module = true, bags = true, before = function()
        require("bagworld").world({})()
        require("bookworld").world({})()
        rawset(_G, "UnitClass", function() return "Mage", "MAGE" end)
    end })
    settle()
    local Window, Book = DUI:GetModule("Bags").ns.Window, DUI.Book.Window
    local f = { portrait = UIParent:CreateTexture(), portraitRim = UIParent:CreateTexture() }
    Window.SetPortrait(f, DUI.ClassIcon("MAGE"))
    T.eq(f.portrait:GetTexture(), art(ns, "MAGE", 64))
    T.eq(coords(f.portrait:GetTexCoord()), "0 1 0 1")
    Book.Open("spells")
    local own = ns.Player.OwnClass()
    T.eq(Book.frame.portrait:GetTexture(), art(ns, own, 64))
    pick(ns, "HeavyInk")
    T.eq(Book.frame.portrait:GetTexture(), art(ns, own, 64, "HeavyInk"))
    switch(ns, false)
    T.eq(Book.frame.portrait:GetTexture(), DUI.MEDIA .. "class\\" .. own:lower() .. ".tga")
    T.eq(coords(Book.frame.portrait:GetTexCoord()), "0 1 0 1")
end)

T.test("class icons: the rows and the page that pick Daylight UI's say PenUltimate UI's portraits show, and stay live", function()
    local DUI, ns = stub.LoadPlugin({ module = true, nameplates = true, tooltip = true, chat = true, infopanel = true })
    settle()
    local AT, O = "Unit frames > Portraits > General", DUI.Options
    local function row(id, key)
        local page = O.GetPage(id)
        for _, group in ipairs(page.groups) do
            for _, item in ipairs(group.items) do if item.key == key then return O.IsDisabled(page, item), O.Desc(page, item) end end
        end
        error(id .. " has no row " .. key)
    end
    local ROWS = { ["Chat.chat"] = "tileArt", ["Tooltip.tooltip"] = "portraits" }
    local SYMBOLS = { ["Nameplates.friendly"] = "friendly.classIcon", ["InfoPanel.meter"] = "win.icons" }
    local gallery = O.GetPage("UnitFrames.portraits")
    for _ = 1, 2 do
        for id, key in pairs(SYMBOLS) do
            local off, words = row(id, key)
            T.falsy(off, id)
            T.truthy(words:find("class symbols", 1, true), words)
        end
        for id, key in pairs(ROWS) do
            local gray, tip = row(id, key)
            T.truthy(tip:find(AT, 1, true), id .. ": " .. tip)
            T.falsy(gray, id)
        end
        local _, n = gallery.desc:gsub(AT, "")
        T.eq(n, 1, gallery.desc)
        switch(ns, false)
        for id, key in pairs(ROWS) do T.falsy(select(2, row(id, key)):find(AT, 1, true), id) end
        for id, key in pairs(SYMBOLS) do T.falsy(select(2, row(id, key)):find("class symbols", 1, true), id) end
        T.falsy(gallery.desc:find("PenUltimateUI", 1, true), gallery.desc)
        switch(ns, true)
    end
end)

T.test("class icons: every file ships, no smaller than the icon", function()
    local _, ns = plates()
    local M = ns.Media
    for _, c in ipairs({ { 12, 32 }, { 32, 32 }, { 33, 64 }, { 65, 128 }, { 200, 128 } }) do
        T.eq(M.RoundIcon("CelInk", "MAGE", c[1]), art(ns, "MAGE", c[2], "CelInk"))
    end
    for _, c in ipairs(M.PORTRAIT_COLLECTIONS) do
        for _, token in ipairs(M.PORTRAIT_CLASSES) do
            for _, n in ipairs(M.ROUND_ICONS) do
                local path = M.RoundIcon(c, token, n):gsub("^Interface\\AddOns\\PenUltimateUI\\", stub.PLUGIN_DIR):gsub("\\", "/")
                local fh = io.open(path, "rb")
                T.truthy(fh, path)
                T.eq(fh:seek("end"), 18 + 4 * n * n, path)
                fh:close()
            end
        end
    end
end)

T.test("class icons: every size of symbol ships, 36 apart from each other, none for a class with none or a hidden one", function()
    local _, ns = plates()
    local M = ns.Media
    for _, n in ipairs(M.SYMBOL_SIZES) do
        local seen, file = {}, nil
        for _, token in ipairs(M.PORTRAIT_CLASSES) do
            for k = 0, 3 do
                local at, l, r, t, b = M.ClassSymbol(token, n, M.SPECS[token][k])
                T.eq(file or at, at)
                T.truthy(l > 0 and t > 0 and r < 1 and b < 1)
                T.falsy(seen[l .. " " .. t], token .. k)
                file, seen[l .. " " .. t] = at, true
            end
        end
        local side = n <= 19 and 128 or n <= 40 and 256 or 512
        local fh = io.open((file:gsub("^Interface\\AddOns\\PenUltimateUI\\", stub.PLUGIN_DIR):gsub("\\", "/")), "rb")
        T.truthy(fh, file)
        T.eq(fh:seek("end"), 18 + 4 * side * side + 26, file)
        fh:close()
    end
    T.eq(M.ClassSymbol("MAGE", 1), (M.ClassSymbol("MAGE", 16)))
    T.eq(M.ClassSymbol("MAGE", 200), (M.ClassSymbol("MAGE", 64)))
    T.isnil(M.ClassSymbol("TINKER", 27))
    T.isnil(M.ClassSymbol(S("MAGE"), 27))
end)

T.test("class icons: retail's classes, their specs and Guardian are 17 symbols in files of their own", function()
    local _, ns = plates()
    local M = ns.Media
    local keys = { { "DRUID", 104 } }
    for _, token in ipairs({ "DEATHKNIGHT", "DEMONHUNTER", "MONK", "EVOKER" }) do
        keys[#keys + 1] = { token }
        for _, id in ipairs(M.SPECS[token]) do keys[#keys + 1] = { token, id } end
    end
    T.eq(#keys, 17)
    for _, n in ipairs(M.SYMBOL_SIZES) do
        local side, seen = n <= 19 and 128 or n <= 40 and 256 or 512, {}
        for _, k in ipairs(keys) do
            local file, l, r, t, b = M.ClassSymbol(k[1], n, k[2])
            T.eq(file, "Interface\\AddOns\\PenUltimateUI\\Media\\ClassSymbols\\Retail-" .. n .. ".tga")
            T.truthy(l > 0 and t > 0 and r < 1 and b < 1)
            T.eq((r - l) * side, n)
            T.eq((b - t) * side / 2, n)
            T.falsy(seen[l .. " " .. t], k[1] .. tostring(k[2]))
            seen[l .. " " .. t] = true
        end
        local fh = io.open(stub.PLUGIN_DIR .. "Media/ClassSymbols/Retail-" .. n .. ".tga", "rb")
        T.truthy(fh, n)
        T.eq(fh:seek("end"), 18 + 4 * side * side / 2 + 26)
        fh:close()
    end
end)

T.test("class icons: a crowd of plates asks for no new text and little work", function()
    local units = {}
    for i = 1, 40 do units["nameplate" .. i] = PW.friendPlayer("Friend" .. i, ({ "PRIEST", "ROGUE", "MAGE" })[i % 3 + 1]) end
    local DUI, ns = plates(units)
    local N = DUI:GetModule("Nameplates").ns
    local list = {}
    for i = 1, 40 do list[i] = PW.show("nameplate" .. i) end
    local function cost()
        local n = 0
        debug.sethook(function() n = n + 1 end, "", 100)
        for _, p in ipairs(list) do N.Plate.ShowClassIcon(p, "PRIEST") end
        debug.sethook()
        return n * 100 / #list
    end
    jit.off()
    local ours = cost()
    switch(ns, false)
    local theirs = cost()
    jit.on()
    print(("class icons: %d instructions a plate, Daylight UI alone %d"):format(ours, theirs))
    -- Tests run without LuaJIT's compiler, so every instruction counts: 937 now, 885 before retail's symbols.
    -- Retail reads the player's spec too: 1257, plus 2 percent.
    T.truthy(ours - theirs < (DUI.IS_RETAIL and 1290 or 960), ours .. " against " .. theirs)
end)

-- A player whose spec Daylight UI has read from an inspect: guid -> the tree with the most points.
local function specs(DUI, trees)
    local byGuid, of = DUI.Specs.ByGUID, DUI.Specs.Of
    DUI.Specs.ByGUID = function(guid) return trees[guid] and { top = trees[guid] } or byGuid(guid) end
    DUI.Specs.Of = function(unit)
        local guid = UnitGUID(unit)
        return trees[guid] and { top = trees[guid] } or of(unit)
    end
end

T.test("spec icons: a plate shows the class until the spec is known, then eases into the spec's symbol", function()
    local DUI, ns, p, q = plates()
    local tick = function(s) stub.RunOnUpdate(DUI.Motion.Driver(), s) end
    tick(1)
    local trees, guid = {}, UnitGUID("nameplate1")
    T.truthy(guid)
    specs(DUI, trees)
    trees[guid] = 3
    DUI.Fire("SpecKnown", guid)
    local icon = p.classIcon.icon
    T.eq(coords(icon:GetTexCoord()), coords(select(2, ns.Media.ClassSymbol("PRIEST", 27, 258))))
    T.truthy(icon:GetAlpha() < 1, "not whole at once")
    tick(1)
    T.eq(icon:GetAlpha(), 1)
    symbol(ns, q.classIcon.icon, "ROGUE", 27)
    switch(ns, false)
    T.falsy(icon:GetTexture():find("PenUltimateUI", 1, true), "Daylight UI's own again")
end)

T.test("spec icons: each talent tree has its spec, and a tie, a hidden player or another class's spec has none", function()
    local DUI, ns = plates()
    local trees = { ["Player-1-A"] = 2 }
    specs(DUI, trees)
    local Of = ns.ClassSpecs.Of
    T.eq(Of("MAGE", "Player-1-A"), 63)
    T.eq(Of("DRUID", "Player-1-A"), 103)
    T.isnil(Of("MAGE", "Player-1-B"))
    T.isnil(Of("MAGE", nil))
    T.isnil(Of("TINKER", "Player-1-A"))
    T.isnil(Of("MAGE", S("Player-1-A")))
    T.isnil(Of(S("MAGE"), "Player-1-A"))
    T.eq(Of("MAGE", 64), 64)
    T.isnil(Of("MAGE", 71))
    T.eq(coords(DUI.Style.ClassIcon("MAGE", "Player-1-A")), coords(ns.Media.ClassSymbol("MAGE", 18 * ns.Layout.PxPerUnit(), 63)), "the guild's list")
end)

T.test("spec icons: on retail the game's spec is asked for, by unit or GUID, and never on Forever", function()
    local DUI, ns = stub.LoadPlugin({ module = true })
    local U, Of, asked = DUI:GetModule("UnitFrames").ns.UnitSpec, ns.ClassSpecs.Of, 0
    U.Of = function(unit, class) asked = asked + 1 return unit == "player" and class == "MONK" and 269 or nil end
    U.OfGuid = function(guid) asked = asked + 1 return ({ ["Player-1-A"] = 104, ["Player-1-B"] = 1480, ["Player-1-C"] = S(62) })[guid] end
    if not DUI.IS_RETAIL then
        Of("MONK", "player")
        T.eq(asked, 0, "Forever")
    end
    DUI.IS_RETAIL = true
    T.eq(Of("MONK", "player"), 269)
    T.eq(Of("DRUID", "Player-1-A"), 104)
    T.eq(Of("DEMONHUNTER", "Player-1-B"), 1480)
    T.isnil(Of("DRUID", "Player-1-B"), "another class's")
    T.isnil(Of("MAGE", "Player-1-C"), "a hidden one")
    T.isnil(Of("MAGE", "Player-1-D"), "not known")
    T.isnil(Of("MAGE", "sample"))
    DUI.IS_RETAIL = false
end)

T.test("spec icons: a plate has them with Daylight UI's unit frames off too", function()
    local DUI, ns, p = plates()
    switch(ns, false)
    DUI.ClassIcon = nil
    switch(ns, true)
    specs(DUI, { ["Player-1-N"] = 1 })
    ns.Daylight.RepaintPlateIcons("Player-1-N")
    T.eq(coords(p.classIcon.icon:GetTexCoord()), coords(select(2, ns.Media.ClassSymbol("PRIEST", 27, 256))))
end)

T.test("spec icons: Daylight UI's own meter rows have the class in a fight, when it guesses whose they are", function()
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true })
    settle()
    specs(DUI, { ["Player-1-A"] = 3, [UnitGUID("player")] = 1 })
    local panel = DUI:GetModule("InfoPanel").ns
    panel.Meter.guids.MAGE = "Player-1-A"
    local px = 18 * ns.Layout.PxPerUnit()
    local function row(src) src.classFilename = "MAGE" return coords(panel.Rows.ClassIcon("MAGE", src)) end
    T.eq(row({ sourceGUID = "Player-1-A" }), coords(ns.Media.ClassSymbol("MAGE", px, 64)))
    T.eq(row({ sourceGUID = S("Player-1-A") }), coords(ns.Media.ClassSymbol("MAGE", px)))
    T.eq(row({ sourceGUID = S("Player-1-Me"), isLocalPlayer = true }), coords(ns.Media.ClassSymbol("MAGE", px, 62)))
end)

T.test("spec icons: your own follows your talents", function()
    local DUI, ns = plates()
    local guid = UnitGUID("player")
    local trees = { [guid] = 1 }
    specs(DUI, trees)
    T.eq(ns.ClassSpecs.Of("WARRIOR", "player"), 71)
    trees[guid] = 3
    DUI.Fire("SpecKnown", guid)
    T.eq(ns.ClassSpecs.Of("WARRIOR", guid), 73)
end)

T.test("spec icons: Daylight UI looks specs up for PenUltimate UI only while it is on", function()
    local asked = {}
    local DUI, ns = plates()
    DUI.Specs.Use = function(key, on) if key == "PenUltimateUI" then asked[#asked + 1] = tostring(on) end end
    switch(ns, false)
    switch(ns, true)
    T.eq(table.concat(asked, ", "), "false, true")
end)
