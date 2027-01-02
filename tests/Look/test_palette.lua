local stub = require("stub")
local W = require("profiles_world")
local hidden = require("hidden_world")

-- The color presets (PenUltimateUI/Look/Palette.lua, Study 092): which one a player has, what each sets, a preview that saves nothing, and the
-- colors a player set.

local function hex(c)
    return string.format("%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end

local function clean() T.eq(table.concat(stub.errors, "\n"), "", "no Lua error") end

local function load(saved)
    local _, ns = W.load(saved, { before = function() stub.units.player = { name = "Pinno", class = "WARLOCK", isPlayer = true } end })
    stub.RunTimers()
    return ns
end

local function choose(ns, id)
    T.truthy(ns.Palette.Choose(id), id)
    stub.RunTimers()
end

local function windows(ns) return ns.WindowPreview.Values() end

T.test("full color is the default: night ink, class title bars and headers, a band along bars", function()
    local ns = load()
    local S, v = ns.Style, windows(ns)
    T.eq(ns.Palette.Chosen(), "full")
    T.eq(hex(S.COMIC.panel), "10173a", "the shared ground")
    T.eq(hex(v.body.color), "10173a", "the windows' ground")
    T.eq(hex(v.boxHead.color), hex(S.WindowPigment()), "box headers are the class color")
    T.truthy(v.titleBar and v.character.titleBar, "title bars")
    T.truthy(S.Light(S.TitleBar.color) <= 0.12, "pale words read on the title bar")
    T.near(S.Foot.alpha, 0.3, 1e-6)
    clean()
end)

T.test("dark mode is the look before the presets", function()
    local ns = load()
    choose(ns, "dark")
    local S, v = ns.Style, windows(ns)
    for want, c in pairs({ ["15161a"] = S.COMIC.panel, ffcf49 = S.COMIC.gold, f5f3ea = S.COMIC.paper, ["6fe07a"] = S.GOOD,
        c93a32 = S.HARM, ["22242b"] = v.strip.color, ["30333d"] = v.boxHead.color }) do
        T.eq(hex(c), want)
    end
    T.falsy(S.TitleBar or S.BoxHead or S.Foot, "no title bar, header or band")
    clean()
end)

T.test("no preset changes a class color", function()
    local ns = load()
    local was = {}
    for token, pair in pairs(ns.Style.M028.classes) do was[token] = hex(pair[1]) .. hex(pair[2]) end
    for _, p in ipairs(ns.Palette.Choices()) do
        choose(ns, p[1])
        for token, pair in pairs(ns.Style.M028.classes) do T.eq(hex(pair[1]) .. hex(pair[2]), was[token], p[1] .. " " .. token) end
    end
    T.eq(hex(ns.Style.M028.classes.WARLOCK[1]), "c084ff")
end)

T.test("a preview shows a preset, saves nothing and goes back", function()
    local ns = load()
    ns.Palette.Preview("dark")
    stub.RunTimers()
    T.eq(hex(ns.Style.COMIC.panel), "15161a", "shown")
    T.eq(ns.Links.Stored("color.preset"), nil, "nothing saved")
    ns.Palette.Back()
    stub.RunTimers()
    T.eq(hex(ns.Style.COMIC.panel), "10173a", "back")
    T.truthy(ns.Style.TitleBar)
    clean()
end)

T.test("a color the player changed on another page stays through every preset", function()
    local ns = load()
    ns.Daylight.SetOwn("windows.bodyColor", { 0.5, 0.25, 0.125 })
    ns.Daylight.SetOwn("windows.stripHeadColor", { 0.2, 0.4, 0.6 })
    for _, p in ipairs(ns.Palette.Choices()) do
        choose(ns, p[1])
        local v = windows(ns)
        T.eq(hex(v.body.color), hex({ 0.5, 0.25, 0.125 }), p[1])
        T.eq(hex(v.boxHead.color), hex({ 0.2, 0.4, 0.6 }), p[1])
    end
    clean()
end)

T.test("a part changed on the Colors page goes over the preset, and picking a preset clears it", function()
    local ns = load()
    local red = { 0.8, 0.1, 0.1 }
    for key, v in pairs({ ["color.ground"] = red, ["bar.source"] = "none", ["foot.opacity"] = 0 }) do
        T.truthy(ns.Links.SetGlobal(key, v), key)
        ns.Links.Changed(key)
    end
    stub.RunTimers()
    T.eq(hex(ns.Style.COMIC.panel), hex(red))
    T.falsy(ns.Style.TitleBar or ns.Style.Foot)
    choose(ns, "full")
    T.eq(hex(ns.Style.COMIC.panel), "10173a")
    T.truthy(ns.Style.TitleBar and ns.Style.Foot)
    clean()
end)

T.test("the chat's unread counts and the words in the accent read on the header in every preset and class color", function()
    local ns = load()
    hidden.Colors()
    local S, st = ns.Style, ns.ChatPanel.Store()
    local function least(c)
        local out = 21
        for _, g in ipairs(S.HeaderGrounds(st["window.rail.color"])) do out = math.min(out, S.Contrast(c, g)) end
        return out
    end
    for token in pairs(hidden.COLORS) do
        stub.units.player.class = token
        for _, p in ipairs(ns.Palette.Choices()) do
            choose(ns, p[1] == "full" and "dark" or "full")     -- so that the class is read again
            choose(ns, p[1])
            T.eq(hex(S.Accent()), hex({ ns.API.ClassColor(token) }), token .. ": lines keep the class color")
            for _, g in ipairs(S.HeaderGrounds(S.COMIC.panel)) do
                T.truthy(S.Contrast(S.AccentWords(), g) >= S.TEXT_READS, table.concat({ p[1], token, "words", hex(S.AccentWords()) }, " "))
            end
            for _, source in ipairs({ "class", "accent" }) do
                st.unreadSource = source
                local c = ns.ChatPanel.UnreadLook(st)
                T.truthy(least(c) >= S.TEXT_READS, table.concat({ p[1], token, source, hex(c), least(c) }, " "))
            end
        end
    end
    st.unreadSource, st.unreadColor = "custom", { 0, 0, 0.5 }
    T.eq(hex(ns.ChatPanel.UnreadLook(st)), "000080", "the player's own color stays")
    clean()
end)

T.test("a changed color says the settings window is drawn, so its row need not draw it again", function()
    local ns = load()
    local drawn, refresh = 0, ns.Workspace.Refresh
    ns.Workspace.Refresh = function(...) drawn = drawn + 1 return refresh(...) end
    ns.Links.SetGlobal("foot.opacity", 0.55)
    T.eq(ns.Links.Changed("foot.opacity"), true, "drawn")
    T.eq(drawn, 1, "once")
    T.falsy(ns.Links.Changed("foot.opacity"), "nothing changed")
    stub.combat = true
    ns.Links.SetGlobal("foot.opacity", 0.65)
    T.falsy(ns.Links.Changed("foot.opacity"), "the colors wait for the end of the fight")
    stub.combat = false
    T.eq(drawn, 1)
    clean()
end)
