local stub = require("stub")
local W = require("banner_world")

-- A part's own border, shadow and background (Daylight UI's "global style" off), on PenUltimate UI's box, placard and reputation bar.

local RETAIL = os.getenv("PENULTIMATEUI_GAME") == "retail"

local function load()
    local w = W.load()
    w.ns.Daylight.SetOwn("windows.enabled", true)
    stub.RunTimers()
    w.DUI.SetTestMode(true)
    w:settle()
    return w, w.DUI, w.ns
end

local function noErrors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end
local function color(t) return ("%.2f %.2f %.2f"):format(t:GetVertexColor()) end
local function alpha(t) return tonumber(("%.2f"):format((select(4, t:GetVertexColor())))) end

-- What shows of box b, as text.
local function shows(b)
    local p, out = b.print or { drop = {}, line = {} }, { tostring(b.size), color(b.top), alpha(b.top), color(b.back), alpha(b.back) }
    for _, t in ipairs({ p.drop.right, p.drop.bottom, p.line.top }) do
        local _, _, _, x, y = t:GetPoint(1)
        out[#out + 1] = ("%s %s %s %.2f %.2f"):format(tostring(t:IsShown()), color(t), alpha(t), x or 0, y or 0)
    end
    return table.concat(out, "|")
end

-- As was, but for an opacity, which starts at the nearest step of its slider.
local function starts(now, was)
    local a, b = {}, {}
    for v in now:gmatch("[^| ]+") do a[#a + 1] = v end
    for v in was:gmatch("[^| ]+") do b[#b + 1] = v end
    for i, v in ipairs(b) do
        if a[i] ~= v then T.near(tonumber(a[i]), tonumber(v), 0.026, "it starts as it was: " .. now .. " / " .. was) end
    end
end

local function boxTest(name, path, find)
    T.test("own looks: " .. name .. ": each setting shows at once on PenUltimate UI's box, and none before the global style is off", function()
        local w, DUI, ns = load()
        local s = find(w)
        local b = s and ns.Shells.Box(s)
        T.truthy(b, "PenUltimate UI's box")
        local function set(key, v) DUI:Set("QoL", path .. "." .. key, v) end
        local was = shows(b)
        set("borderPx", 5)
        set("windowAlpha", 0.3)
        T.eq(shows(b), was, "the global style on: as every box")
        DUI:Set("QoL", path .. ".borderPx", DUI.DB.GENERAL_DEFAULTS.borderPx)
        DUI:Set("QoL", path .. ".windowAlpha", DUI.DB.GENERAL_DEFAULTS.windowAlpha)
        set("global", false)
        starts(shows(b), was)

        for _, step in ipairs({ { "borderPx", 7 }, { "borderAlpha", 0.5 }, { "borderColor", "custom" }, { "borderCustom", { 0.1, 0.9, 0.2 } },
            { "shadowPx", 11 }, { "shadowAlpha", 0.4 }, { "shadowColor", "custom" }, { "shadowCustom", { 0.8, 0.1, 0.1 } },
            { "windowAlpha", 0.2 }, { "windowTint", "custom" }, { "windowTintColor", { 0.2, 0.3, 0.7 } } }) do
            local before = shows(b)
            set(step[1], step[2])
            T.truthy(shows(b) ~= before, step[1] .. " shows")
        end
        T.eq(b.size, 7)
        T.eq(color(b.top), "0.10 0.90 0.20")
        T.eq(alpha(b.top), 0.5)
        T.eq(color(b.back), "0.20 0.30 0.70")
        T.eq(alpha(b.back), 0.2)
        T.eq(color(b.print.drop.right), "0.80 0.10 0.10")
        T.eq(alpha(b.print.drop.right), 0.4)
        set("borderAlpha", 0)
        T.eq(alpha(b.top), 0)
        T.truthy(b.print.drop.right:IsShown(), "the shadow stays with no border")

        local own = shows(b)
        ns.Links.SetGlobal("panel.border.size", 2)
        ns.Links.Changed("panel.border.size")
        w:settle()
        T.eq(shows(b), own, "Global appearance leaves it alone")
        set("global", true)
        ns.Links.SetGlobal("panel.border.size", nil)
        noErrors()
    end)
end

boxTest("flight timer", "flightFrame", function() return _G.DaylightUIFlightTimer.f.box.shell end)

T.test("own looks: the global style back on gives the shared look back", function()
    local _, DUI, ns = load()
    local b = ns.Shells.Box(_G.DaylightUIFlightTimer.f.box.shell)
    local was = shows(b)
    DUI:Set("QoL", "flightFrame.global", false)
    DUI:Set("QoL", "flightFrame.borderPx", 9)
    DUI:Set("QoL", "flightFrame.windowAlpha", 0.1)
    T.truthy(shows(b) ~= was)
    DUI:Set("QoL", "flightFrame.global", true)
    T.eq(shows(b), was)
    noErrors()
end)

T.test("own looks: a look the player had before stays as it is saved", function()
    local _, DUI = load()
    DUI:Set("QoL", "flightFrame.borderPx", 3)
    DUI:Set("QoL", "flightFrame.shadowPx", 9)
    DUI:Set("QoL", "flightFrame.global", false)
    T.eq(DUI:Get("QoL", "flightFrame.borderPx"), 3)
    T.eq(DUI:Get("QoL", "flightFrame.shadowPx"), 9)
end)

-- What shows of the placard of ribbon row.
local function placard(ns, row)
    local c = ns.LootFeed.Of(row).card
    return ("%s|%s %s|%s %s %s|%s|%s"):format(c.key, color(c.fill), alpha(c.fill), tostring(c.drop:IsShown()), color(c.drop), alpha(c.drop),
        c.fill:IsShown() and "fill" or "none", tostring(c.ink.key or ""))
end

T.test("own looks: loot feed: its placards take the feed's own border, shadow and background", function()
    local _, DUI, ns = load()
    local row = ns.Daylight.LootFeed.Rows()[1]
    T.truthy(ns.LootFeed.On() and row, "a ribbon")
    local c = ns.LootFeed.Of(row).card
    local function set(key, v) DUI:Set("QoL", key, v) end
    local fill, drop, key = alpha(c.fill), alpha(c.drop), c.key
    set("lootFeedFrame.global", false)
    T.near(alpha(c.fill), fill, 0.026, "it starts as it was")
    T.near(alpha(c.drop), drop, 0.026)
    T.eq(c.key, key)
    for _, step in ipairs({ { "borderPx", 8 }, { "shadowPx", 10 }, { "shadowAlpha", 0.3 }, { "shadowColor", "custom" }, { "shadowCustom", { 1, 0, 0 } },
        { "windowAlpha", 0.5 }, { "windowTint", "custom" }, { "windowTintColor", { 0.2, 0.3, 0.7 } } }) do
        local before = placard(ns, row)
        set("lootFeedFrame." .. step[1], step[2])
        T.truthy(placard(ns, row) ~= before, step[1] .. " shows")
    end
    T.eq(color(c.fill), "0.20 0.30 0.70")
    T.eq(alpha(c.fill), 0.5)
    set("lootFeedBack", false)
    T.eq(alpha(c.fill), 0, "no background")
    set("lootFeedFrame.global", true)
    T.eq(alpha(c.fill), 0, "none with the feed's own placards either")
    set("lootFeedBack", true)
    T.eq(alpha(c.fill), fill, "as it was")
    T.eq(c.key, key)
    noErrors()
end)

if not RETAIL then
    boxTest("battlegrounds", "bgFrame", function(w)
        for _, s in ipairs(w.ns.Daylight.Shells.All()) do
            local _, path = w.ns.Daylight.Shells.Part(s)
            local b = path == "bgFrame" and s:IsVisible() and w.ns.Shells.Box(s)
            if b and not (b.noLeft or b.noRight) then return s end      -- a base's chip: the leaning boxes have no shadow
        end
    end)
end

T.test("own looks: the reputation bar: a text size and a border of its own, else the experience bar's", function()
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, before = function()
        _G.C_Reputation = { GetWatchedFactionData = function()
            return { name = "Argent Dawn", factionID = 529, reaction = 5, currentReactionThreshold = 3000, nextReactionThreshold = 9000, currentStanding = 4500 }
        end }
    end })
    stub.RunTimers()
    DUI:Set("InfoPanel", "rep.enabled", true)
    stub.RunTimers()
    ns.RepBar.Draw()
    T.truthy(ns.RepBar.On())
    local f = ns.RepBar.Face()
    local function card() return f.comic.card end
    local function size() return (select(2, f.center:GetFont())) end
    local xp = ns.XPBar.Settings()
    T.truthy(ns.XPComic.On(xp))
    local was, key = size(), card().key

    DUI:Set("InfoPanel", "rep.shell.borderPx", 9)
    T.eq(card().key, key, "its own look off: the experience bar's")
    DUI:Set("InfoPanel", "rep.textSize", 24)
    T.truthy(size() > was * 1.4, "its text size")
    DUI:Set("InfoPanel", "rep.shell.own", true)
    T.truthy(card().key ~= key, "its border")
    for _, step in ipairs({ { "borderPx", 3 }, { "shadowPx", 9 } }) do
        local before = card().key
        DUI:Set("InfoPanel", "rep.shell." .. step[1], step[2])
        T.truthy(card().key ~= before, step[1])
    end
    DUI:Set("InfoPanel", "rep.shell.shadowColor", "custom")
    DUI:Set("InfoPanel", "rep.shell.shadowCustom", { 0.8, 0.1, 0.1 })
    T.eq(color(card().drop), "0.80 0.10 0.10")
    T.eq(xp.borderSize, ns.XPBar.Settings().borderSize, "the experience bar keeps its own")
    DUI:Set("InfoPanel", "rep.shell.own", false)
    DUI:Set("InfoPanel", "rep.textSize", DUI:GetModule("InfoPanel").defaults.rep.textSize)
    T.eq(card().key, key, "as it was")
    T.eq(size(), was)
    noErrors()
end)
