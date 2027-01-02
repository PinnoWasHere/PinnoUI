local stub = require("stub")
local H = require("pu_harness")

-- PenUltimate UI's fonts and bar textures by name (D23, docs/tasks/shared-media-names.yaml), on the real SharedMedia library Daylight UI
-- ships: Daylight UI's own lists hold them, a pick saved under an old name still draws, and no menu has a font or a bar twice.

local BARS = { SoftRelief = "Comic Relief", Embedded = "Comic Embedded", Glass = "Comic Glass", Inlay = "Comic Inlay", Porcelain = "Comic Porcelain" }
local FONTS = { KomikaDisplay = "Comic Letters", KomikaAxis = "Comic Smash", AsapCondensed500 = "Comic Standard", AsapCondensed600 = "Comic Text", AsapCondensed700 = "Comic Title",
    AsapCondensed600Italic = "Comic Slant Fine", AsapCondensed700Italic = "Comic Slant",
    Pinline450 = "Comic Page", Pinline600 = "Comic Page Bold", Pinline450Tabular = "Comic Page Num" }
local BACKGROUNDS = { "Comic Dots", "Comic Corner", "Comic Fade", "Comic Grain", "Comic Slate" }
local OLD = {
    font = { AsapCondensed500 = "Asap Condensed 500", AsapCondensed600 = "Asap Condensed 600", AsapCondensed700 = "Asap Condensed 700",
        AsapCondensed700Italic = "Asap Condensed 700 Italic" },
    statusbar = { SoftRelief = "Pinline.SoftRelief", Embedded = "Pinline.Embedded", Glass = "Pinline.Glass", Inlay = "Pinline.Inlay",
        Porcelain = "Pinline.Porcelain" },
}

-- The names between those and today's: kind, name, key.
local FORMER = {
    { "font", "pUI 500", "AsapCondensed500" }, { "font", "pUI Numbers", "AsapCondensed500" }, { "font", "pUI 600", "AsapCondensed600" },
    { "font", "pUI 700", "AsapCondensed700" }, { "font", "pUI 700 Italic", "AsapCondensed700Italic" },
    { "font", "Pinno 600", "Pinline600" }, { "font", "Pinno 450", "Pinline450" }, { "font", "Pinno 450 Tabular", "Pinline450Tabular" },
    { "statusbar", "pUI Soft Relief", "SoftRelief" }, { "statusbar", "pUI Embedded", "Embedded" }, { "statusbar", "pUI Glass", "Glass" },
    { "statusbar", "pUI Inlay", "Inlay" }, { "statusbar", "pUI Porcelain", "Porcelain" },
}

local function library()
    _G.C_UIFileAsset = { IsKnownFile = function() return true end }
    _G.securecallfunction = function(f, ...) return f(...) end
    _G.strmatch, _G.GetLocale = string.match, function() return "enUS" end
    for _, name in ipairs({ "LibStub/LibStub", "CallbackHandler-1.0/CallbackHandler-1.0", "LibSharedMedia-3.0/LibSharedMedia-3.0" }) do
        assert(loadfile(H.DUI_ROOT .. "Libs/" .. name .. ".lua"))()
    end
end

local GLOBALS = { "LibStub", "C_UIFileAsset", "strmatch", "GetLocale", "securecallfunction", "UnitXP", "UnitXPMax", "UnitLevel", "GetMaxPlayerLevel" }

-- test(DUI, ns, lib) with the real library in place, and the globals back after it. o.saved is the saved file it starts on,
-- o.before(lib) runs before Daylight UI loads, o.atLogin(DUI, ns) before the first frame.
local function with(o, test)
    local was = {}
    for _, name in ipairs(GLOBALS) do was[name] = rawget(_G, name) end
    local ok, err = pcall(function()
        local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, nameplates = true, before = function()
            library()
            if o.saved then _G.DaylightUIDB = o.saved end
            if o.before then o.before(LibStub("LibSharedMedia-3.0")) end
        end })
        if o.atLogin then o.atLogin(DUI, ns) end
        stub.RunTimers()
        test(DUI, ns, LibStub("LibSharedMedia-3.0"))
        T.eq(table.concat(stub.errors, "\n"), "")
    end)
    for _, name in ipairs(GLOBALS) do _G[name] = was[name] end
    if not ok then error(err, 0) end
end

-- The saved file of a player who set these up and logged out.
local function savedBy(setup)
    local file
    with({}, function(DUI, ns)
        setup(DUI, ns)
        stub.RunTimers()
        stub.FireEvent("PLAYER_LOGOUT")
        file = DUI.DB.Copy(_G.DaylightUIDB)
    end)
    return file
end

local function count(choices)
    local seen = {}
    for _, c in ipairs(choices) do
        local name = c.text or c[2]
        seen[name] = (seen[name] or 0) + 1
    end
    return seen
end

T.test("shared media: Daylight UI's bar and font lists hold ours by their names, once, and no old name", function()
    with({}, function(DUI)
        local bars = count(DUI.API.SettingInfo("general", "barTexture").choices)
        for _, name in pairs(BARS) do T.eq(bars[name], 1, name) end
        for _, name in pairs(OLD.statusbar) do T.isnil(bars[name], name) end
        local fonts = count(DUI.API.SettingInfo("general", "font").choices)
        for _, name in pairs(FONTS) do T.eq(fonts[name], 1, name) end
        for _, name in pairs(OLD.font) do T.isnil(fonts[name], name) end
        for _, f in ipairs(FORMER) do T.isnil((f[1] == "font" and fonts or bars)[f[2]], f[2]) end
    end)
end)

T.test("shared media: every shared name starts with Comic and has at most 16 characters, and no file is listed twice", function()
    with({}, function(_, ns, lib)
        for kind, want in pairs({ font = 12, statusbar = 5, background = 5 }) do
            local files, ours = {}, 0
            for _, name in ipairs(lib:List(kind)) do
                local file = lib:Fetch(kind, name)
                if file and file:find(ns.Media.ROOT, 1, true) then
                    ours = ours + 1
                    T.truthy(name:find("^Comic %u") and #name <= 16, name)
                    T.falsy(name:find("General"), name)
                    T.isnil(files[file], name .. ": one name a file")
                    files[file] = name
                end
            end
            T.eq(ours, want, kind)
        end
        for _, name in ipairs(BACKGROUNDS) do
            local file = lib:Fetch("background", name, true)
            local disk = io.open(stub.PLUGIN_DIR .. file:sub(#ns.Media.ROOT + 1):gsub("\\", "/"), "rb")
            T.truthy(disk, name .. " is on disk")
            if disk then disk:close() end
        end
    end)
end)

T.test("shared media: a pick saved under a name or key from before draws the same file in PenUltimate UI", function()
    with({}, function(_, ns)
        local M = ns.Media
        for _, f in ipairs(FORMER) do
            local draw, files = M.BarFile, M.Bars
            if f[1] == "font" then draw, files = M.FontFile, M.Fonts end
            T.eq(draw("lsm:" .. f[2]), files[f[3]], f[2])
        end
        T.eq(M.FontFile("AsapCondensedNumbers"), M.Fonts.AsapCondensed500, "the numbers' own key")
        T.eq(M.FontName("AsapCondensedNumbers"), "Comic Standard")
        T.eq(M.Listed("AsapCondensedNumbers"), "AsapCondensed500", "its menu entry")
        M.GeneralStore(true).numberFont = "AsapCondensedNumbers"
        T.eq(M.FontFile(M.GENERAL_NUMBERS), M.Fonts.AsapCondensed500)
    end)
end)

T.test("shared media: PenUltimate UI draws its own file for an old name, whoever has it in SharedMedia", function()
    with({ before = function(lib)
        lib:Register("statusbar", "Pinline.Glass", "Interface\\Theirs.tga")
        lib:Register("font", "Asap Condensed 600", "Fonts\\Theirs.ttf", lib.LOCALE_BIT_western)
    end }, function(_, ns, lib)
        local M = ns.Media
        for key, name in pairs(OLD.statusbar) do
            T.eq(M.BarFile("lsm:" .. name), M.Bars[key], name)
            T.eq(M.BarFile("lsm:" .. BARS[key]), M.Bars[key])
        end
        for key, name in pairs(OLD.font) do T.eq(M.FontFile("lsm:" .. name), M.Fonts[key], name) end
        T.eq(lib:Fetch("statusbar", "Pinline.Glass"), "Interface\\Theirs.tga", "theirs is left alone")
    end)
end)

T.test("shared media: PenUltimate UI's own General font saved under an old name reaches Daylight UI by its new name", function()
    local file = savedBy(function(_, ns)
        ns.Daylight.SetOwn("enabled", true)
        ns.Media.GeneralStore(true).font = "lsm:Asap Condensed 700"
    end)
    with({ saved = file }, function(DUI, ns)
        T.eq(DUI:Get("general", "font"), "lsm:Comic Title")
        T.eq(DUI.Style.FONT, ns.Media.Fonts.AsapCondensed700)
        T.eq(ns.Media.GeneralStore().font, "lsm:Asap Condensed 700", "not rewritten")
    end)
end)

-- Daylight UI's picks under old names: General's font and bars, an area's fill and its background, and a font of its own.
local PICKS = {
    { "general", "font", "font", "Asap Condensed 600", "AsapCondensed600" },
    { "general", "barTexture", "statusbar", "Pinline.Glass", "Glass" },
    { "general", "windowBar", "statusbar", "Pinline.Inlay", "Inlay" },
    { "UnitFrames", "combo.media.barBack", "statusbar", "Pinline.Embedded", "Embedded" },
    { "InfoPanel", "media.xpFont", "font", "Asap Condensed 700", "AsapCondensed700" },
}
local FORMER_PICKS = {
    { "general", "font", "font", "pUI 600", "AsapCondensed600" },
    { "general", "barTexture", "statusbar", "pUI Glass", "Glass" },
    { "general", "windowBar", "statusbar", "pUI Inlay", "Inlay" },
    { "UnitFrames", "combo.media.barBack", "statusbar", "pUI Embedded", "Embedded" },
    { "InfoPanel", "media.xpFont", "font", "pUI Numbers", "AsapCondensed500" },
}

for _, case in ipairs({ { PICKS, true }, { PICKS, false }, { FORMER_PICKS, true }, { FORMER_PICKS, false } }) do
    local picks, on = case[1], case[2]
    T.test("shared media: " .. picks[1][4] .. " and more Daylight UI's settings hold at login draw their files, PenUltimate UI " .. (on and "on" or "off"), function()
        local file = savedBy(function(DUI, ns)
            ns.Daylight.SetOwn("enabled", false)
            for _, p in ipairs(picks) do DUI:Set(p[1], p[2], "lsm:" .. p[4]) end
            ns.Daylight.SetOwn("enabled", on)
        end)
        with({ saved = file, atLogin = function(DUI, ns)
            if not on then T.eq(DUI.Style.FONT, ns.Media.Fonts.AsapCondensed600, "the font Daylight UI builds with at login") end
        end }, function(DUI, ns, lib)
            local M = ns.Media
            for _, p in ipairs(picks) do
                T.eq(DUI.Media.Fetch(p[3], "lsm:" .. p[4]), (p[3] == "font" and M.Fonts or M.Bars)[p[5]], p[4])
                if not (on and p[2] == "font") then T.eq(DUI:Get(p[1], p[2]), "lsm:" .. p[4], "not rewritten") end
            end
            T.eq(M.FontFile("general"), M.Fonts.AsapCondensed600, "the player's Daylight UI font in PenUltimate UI")
            T.falsy(lib:IsValid("statusbar", "Pinline.SoftRelief"), "a name nobody holds is not registered")
            T.falsy(lib:IsValid("font", "Asap Condensed 500"))
        end)
    end)
end

T.test("shared media: the library's tables stay as they were, a protected one too, and an old name is free for others", function()
    local meta = { __metatable = false }
    with({ before = function(lib)
        setmetatable(lib:HashTable("font"), meta)
    end }, function(DUI, ns, lib)
        T.isnil(getmetatable(lib:HashTable("statusbar")))
        T.eq(getmetatable(lib:HashTable("font")), false)
        T.truthy(lib:Register("statusbar", "Pinline.Glass", "Interface\\Theirs.tga"), "another addon can still register it")
        T.eq(lib:Fetch("statusbar", "Pinline.Glass"), "Interface\\Theirs.tga")
        T.eq(DUI.Media.Fetch("font", "lsm:Comic Text"), ns.Media.Fonts.AsapCondensed600)
    end)
end)

T.test("shared media: SharedMedia tells of an old name it takes, and it answers by then", function()
    local told = {}
    with({ before = function(lib)
        lib.RegisterCallback(told, "LibSharedMedia_Registered", function(_, kind, name) told[name] = lib:Fetch(kind, name, true) or false end)
    end, saved = savedBy(function(DUI) DUI:Set("general", "barTexture", "lsm:Pinline.Glass") end) }, function(_, ns)
        T.eq(told["Pinline.Glass"], ns.Media.Bars.Glass)
        T.eq(told["Comic Glass"], ns.Media.Bars.Glass)
    end)
end)

T.test("shared media: a texture and a font whose addon loads late reach every frame that has them picked", function()
    with({ before = function()
        _G.UnitXP, _G.UnitXPMax = function() return 600 end, function() return 1000 end
        _G.UnitLevel, _G.GetMaxPlayerLevel = function() return 52 end, function() return 60 end
        stub.SetScreen(2560, 1440, 0.64)
        stub.SetUnits({ player = { name = "Pinno", class = "WARRIOR", isPlayer = true, health = 620, maxHealth = 1000, pct = 62,
            power = 50, maxPower = 100, powerType = 1, powerToken = "RAGE", guid = "Player-1-0000TEST", level = 60 } })
    end }, function(_, ns, lib)
        local P, M = ns.Player, ns.Media
        ns.Daylight.SetOwn("player.enabled", true)
        ns.Daylight.SetOwn("xp.enabled", true)
        P.Set("fill.texture", "lsm:Late")
        P.Set("power.fill.texture", "lsm:Late")
        P.Set("name.font", "lsm:Late Font")
        ns.XPBar.Set("barTexture", "lsm:Late")
        stub.RunTimers()
        local f = P.Frame()
        local function worn(bar) return f[bar]:GetStatusBarTexture():GetTexture() end
        local function earned() return ns.XPBar.Bar().comic.parts.earned.base:GetTexture() end
        local name, given = f.text.name, {}
        local set = name.SetFont
        name.SetFont = function(self, file, ...) given[file] = true return set(self, file, ...) end
        T.eq(worn("health"), M.WHITE)
        T.eq(earned(), M.WHITE)
        lib:Register("statusbar", "Late", "Interface\\Late.tga")
        lib:Register("font", "Late Font", M.Fonts.Pinline600, lib.LOCALE_BIT_western)
        stub.RunTimers()
        T.eq(worn("health"), "Interface\\Late.tga")
        T.eq(worn("power"), "Interface\\Late.tga")
        T.eq(earned(), "Interface\\Late.tga")
        T.truthy(given[M.Fonts.Pinline600], "the name takes its font")
    end)
end)

T.test("shared media: a PenUltimate UI menu shows an old pick by its new name, marks its one entry and leaves it as saved", function()
    with({}, function(DUI, ns)
        local C, M = ns.Controls, ns.Media
        local parent = CreateFrame("Frame", nil, UIParent)
        parent:SetSize(400, 200)
        local function menu(value, choices)
            local writes = 0
            local d = C.Dropdown(parent, { label = "Pick", choices = choices, get = function() return value end, set = function() writes = writes + 1 end })
            d:Layout(0, 0, 300, 1)
            return d, function() return writes end
        end
        for _, case in ipairs({
            { "lsm:Asap Condensed 600", M.FontChoices, "Comic Text" }, { "lsm:Pinline.SoftRelief", M.BarChoices, "Comic Relief" },
            { "lsm:Pinline.Glass", function() return { { "daylight", "DaylightUI" }, { "lsm:Comic Glass", "Comic Glass" } } end, "Comic Glass" },
        }) do
            local d, writes = menu(case[1], case[2])
            T.eq(d.value:GetText(), case[3])
            T.eq(count(case[2]())[case[3]], 1, case[3] .. ": one entry")
            C.Focus(d)
            C.Key("SPACE")
            T.truthy(C.PopupShown())
            C.Key("ENTER")
            T.eq(writes(), 1, "the lit row is the picked one")
        end
        T.eq(M.FontName("lsm:Asap Condensed 500"), "Comic Standard")
        for _, list in ipairs({ M.FontChoices(), M.BarChoices() }) do
            for name in pairs(count(list)) do T.falsy(name:find("^Asap Condensed [567]00") or name:find("^Pinline%."), name) end
        end
    end)
end)

T.test("shared media: the General numbers font is Comic Standard", function()
    with({}, function(_, ns)
        local M = ns.Media
        T.eq(M.FontName(M.GeneralPick(M.GENERAL_NUMBERS)), "Comic Standard")
        T.eq(M.FontFile(M.GENERAL_NUMBERS), M.Fonts.AsapCondensed500)
        T.eq(M.FontChoices("numbers")[1][2], "Comic Standard (General numbers)")
        T.eq(M.FontName(M.DISPLAY), "Comic Letters (Titles)")
        T.eq(M.FontName(M.NAME), "Comic Slant Fine (Names)")
    end)
end)

T.test("shared media: a PenUltimate UI page showing a texture setting of Daylight UI's offers ours over their files and writes Daylight UI's", function()
    with({}, function(DUI, ns)
        DUI:Set("UnitFrames", "combo.media.bar", "lsm:Pinline.Glass")
        local WS, found = ns.Workspace, {}
        for page, tab in pairs({ target = "Combo points" }) do
            WS.Open(page)
            local win = WS.Window()
            for _, b in ipairs(T.sections(win)) do
                if b.text:GetText() == tab then
                    b:GetScript("OnClick")(b)
                    stub.RunTimers()
                    for _, row in ipairs(win.page.rows) do
                        for _, c in ipairs(row.controls or {}) do if c and c.kind == "dropdown" and c.o.label:find("texture") then found[page] = found[page] or c end end
                    end
                end
            end
        end
        for page, c in pairs({ target = found.target or false }) do
            T.truthy(c, page .. " has the row")
            local file
            for _, ch in ipairs(c.o.choices()) do if ch[2] == "Comic Inlay" then file = ch[3] end end
            T.eq(file, ns.Media.Bars.Inlay, page)
        end
        T.eq(found.target.value:GetText(), "Comic Glass", "an old pick of Daylight UI's by its new name")
        found.target.o.set("lsm:Comic Inlay")
        T.eq(DUI:Get("UnitFrames", "combo.media.bar"), "lsm:Comic Inlay")
        WS.Close()
    end)
end)

-- The open page's control labelled label in section tab, clicked open.
local function openControl(ns, page, tab, label)
    local WS = ns.Workspace
    WS.Open(page)
    local win = WS.Window()
    for _, b in ipairs(T.sections(win)) do
        if b.text:GetText() == tab then
            b:GetScript("OnClick")(b)
            for _, row in ipairs(win.page.rows) do
                for _, c in ipairs(row.controls or {}) do if c and c.o.label == label then return c end end
            end
        end
    end
end

T.test("shared media: the Reputation preview wears the experience bar's texture", function()
    with({}, function(DUI, ns)
        local M = ns.Media
        ns.Daylight.SetOwn("xp.enabled", true)
        DUI:Set("InfoPanel", "rep.enabled", true)
        stub.RunTimers()
        ns.XPBar.Set("barTexture", "Inlay")
        local function earned() return ns.WorkspaceXP.Specimen().comic.parts.earned.base:GetTexture() end
        openControl(ns, "xp", "Appearance", "Bar texture")
        T.eq(earned(), M.Bars.Inlay, "the experience bar's own page")
        openControl(ns, "xp", "Reputation", "Experience bar texture")
        T.eq(earned(), M.Bars.Inlay, "the same bar in the reputation's own preview")
        T.truthy(ns.WorkspaceXP.Specimen().frame:IsVisible(), "in this page's own preview")
        ns.Workspace.Close()
    end)
end)

T.test("shared media: a background saved as Pinline.Porcelain keeps its fill file, and its menu shows that file", function()
    with({}, function(_, ns)
        local P, M = ns.Player, ns.Media
        ns.Daylight.SetOwn("player.enabled", true)
        P.Set("architecture", "porcelain")
        for _, case in ipairs({ { "missing.texture", "Health background texture", "health" }, { "track.texture", "Power track texture", "power" } }) do
            P.Set(case[1], "lsm:Pinline.Porcelain")
            stub.RunTimers()
            local c
            for _, tab in ipairs({ "Health", "Power", "Appearance", "Body", "Colors" }) do c = c or openControl(ns, "player", tab, case[2]) end
            T.truthy(c, case[2])
            local files = {}
            for _, ch in ipairs(c.o.choices()) do files[ch[1]] = ch[3] end
            T.eq(files[c.o.get()], M.Bars.Porcelain, "the entry of the pick")
            T.eq(P.Frame()[case[3]].back:GetTexture(), M.Bars.Porcelain, "drawn")
            T.eq(files.Porcelain, M.Backs.Porcelain, "Porcelain itself is its background field")
            P.Set(case[1], "Porcelain")
            T.eq(count(c.o.choices())["Comic Porcelain fill"], nil, "gone once another is picked")
        end
        ns.Workspace.Close()
    end)
end)
