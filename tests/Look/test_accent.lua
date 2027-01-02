local stub = require("stub")
local PW = require("profiles_world")

-- Daylight UI's accent while PenUltimate UI is on (Daylight.HoldAccent; docs/tasks/lane-final-accent.yaml): the player's class
-- color wherever Daylight UI paints it, with the player's own pick kept.

local WORLDS = { "charworld", "questworld", "bagworld", "npcworld", "craftworld", "bookworld", "guildworld", "socialworld",
    "inspectworld", "mailworld", "lfgworld", "legacyworld", "panelworld" }
local CLASSES = { MAGE = { "Mage", 0.25, 0.78, 0.92 }, HUNTER = { "Hunter", 0.67, 0.83, 0.45 } }

local function settle()
    for _ = 1, 4 do stub.RunTimers() end
end

local function class(token)
    rawset(_G, "UnitClass", function() return CLASSES[token][1], token end)
end

local PICKS = {
    custom = function(DUI) DUI:Set("general", "accentColor", { 1, 0, 1 }) DUI:Set("general", "accent", "custom") end,
    customGradient = function(DUI)
        DUI:Set("general", "accentGradient", { count = 3, c1 = { 1, 0, 1 }, c2 = { 1, 0.02, 0.98 }, c3 = { 0.98, 0, 1 },
            c4 = { 1, 0, 1 }, c5 = { 1, 0, 1 } })
        DUI:Set("general", "accent", "customGradient")
    end,
}

local function near(a, b) return type(a) == "number" and math.abs(a - b) < 0.12 end
local function magenta(r, g, b) return near(r, 1) and near(g, 0) and near(b, 1) end

-- Whether a texture, line or text wears the picked accent.
local function wears(r)
    if r:GetObjectType() == "FontString" then
        for hex in (r:GetText() or ""):gmatch("|c[fF][fF](%x%x%x%x%x%x)") do
            local function part(i) return tonumber(hex:sub(i, i + 1), 16) / 255 end
            if magenta(part(1), part(3), part(5)) then return true end
        end
        return magenta(r:GetTextColor())
    end
    local g, flat = rawget(r, "__gradient"), rawget(r, "__colorTexture")
    if type(g) == "table" then
        for _, c in ipairs({ g[2], g[3] }) do if type(c) == "table" and magenta(c.r, c.g, c.b) then return true end end
    end
    return magenta(r:GetVertexColor()) or type(flat) == "table" and magenta(flat[1], flat[2], flat[3])
end

local function path(f, r)
    local out, up, child = {}, f, r
    for _ = 1, 10 do
        if not up then break end
        local key
        for k, v in pairs(up) do if v == child and type(k) == "string" and not k:find("^__") then key = k break end end
        table.insert(out, 1, "." .. (key or "?"))
        local name = up.GetName and up:GetName()
        if name then table.insert(out, 1, name) break end
        child, up = up, up:GetParent()
    end
    return table.concat(out)
end

-- Every region there is that wears the picked accent, on hidden frames too unless seen.
local function found(into, seen)
    local f = EnumerateFrames()
    while f do

        -- PenUltimate UI holds some of Daylight UI's pieces on a hidden frame of its own (holds): nothing draws them.

        for _, r in ipairs(rawget(f, "holds") and not f:IsShown() and {} or { f:GetRegions() }) do
            local ok, is = pcall(wears, r)
            if ok and is and r:GetAlpha() ~= 0 and r:IsShown() and (not seen or f:IsVisible()) then into[path(f, r)] = true end
        end
        f = EnumerateFrames(f)
    end
    return into
end

-- Daylight UI and PenUltimate UI with everything on. Loaded with the pick, as a saved one is.
local function world(token, pick)
    local DUI, ns = stub.LoadPlugin({ module = true, actionbars = true, buffs = true, skins = true, bags = true, nameplates = true,
        tooltip = true, procs = true, qol = true, chat = true, infopanel = true, quests = true, before = function()
            stub.addonMeta.DaylightUI = { Version = "3.4" }
            for _, name in ipairs(WORLDS) do
                local w = require(name)
                if name == "panelworld" then w.world() else w.world({})() end
            end
            class(token)
        end })
    PICKS[pick](DUI)
    settle()
    for key, d in pairs(ns.DEFAULTS) do
        if type(d) == "table" and d.enabled ~= nil then ns.Daylight.SetOwn(key .. ".enabled", true) end
    end
    settle()
    return DUI, ns
end

-- What Daylight UI shows only now and then, each drawn once. each() runs after every one.
local function parade(DUI, each)
    local function M(name) local m = DUI:GetModule(name) return m and m.ns end
    local C, Q, I = M("Chat"), M("QoL"), M("InfoPanel")
    local function try(what, f)
        local ok, err = pcall(f)
        T.truthy(ok, what .. ": " .. tostring(err))
        settle()
        each(what)
    end
    try("the chat's pill and scroll thumb", function()
        local cf = C.Box.Frame()
        for i = 1, 60 do cf:AddMessage("line " .. i) end
        cf:SetScrollOffset(20)
        cf.AtBottom = function() return false end
        C.Feel.Pill()
    end)
    try("a chat bubble", function()
        local outer = CreateFrame("Frame", nil, UIParent)
        outer:SetSize(100, 40)
        outer:SetPoint("CENTER", UIParent, "CENTER")
        local child = CreateFrame("Frame", nil, outer)
        child:SetAllPoints()
        child.String = child:CreateFontString()
        child.String:SetFont("x", 12, "")
        child.String:SetText("Hello there, traveler")
        stub.SetBubbles({ outer })
        C.Bubbles.DressAll()
    end)
    try("test mode", function() DUI.SetTestMode(true) end)
    try("the battleground's start", function() Q.Battleground.PreviewStart() end)
    try("the drawer", function() I.Drawer.Open() end)
    try("the options", function() DUI.OptionsPanel.Show("general") end)
end

local function names(t)
    local out = {}
    for k in pairs(t) do out[#out + 1] = k end
    table.sort(out)
    return out
end

local function none(what, seen)
    local left = names(found({}, seen))
    T.eq(#left, 0, what .. ": still in the player's accent:\n" .. table.concat(left, "\n"))
end

-- How often Daylight UI repainted everything since the last call.
local function repaints(DUI)
    local n = 0
    DUI.On("RepaintCore", function() n = n + 1 end)
    return function()
        local was = n
        n = 0
        return was
    end
end

local function drill(token, pick)
    local DUI, ns = world(token, pick)
    local general = PW.deep(DUI.DB.General())
    parade(DUI, function(what) none(token .. ", " .. pick .. ", " .. what) end)

    -- Off: the player's own is back at once. On again: gone at once.

    local count = repaints(DUI)
    ns.Daylight.SetOwn("enabled", false)
    settle()
    T.eq(count(), 1, "one repaint as it goes")
    T.truthy(#names(found({})) > 60, "the player's own accent is back: " .. #names(found({})))
    ns.Daylight.SetOwn("enabled", true)
    settle()
    T.eq(count(), 1, "one repaint as it comes")
    none(token .. ", " .. pick .. ", on again", true)

    -- What PenUltimate UI's own bars hide waits for its paint until it shows again.

    ns.Daylight.SetOwn("minimap.enabled", false)
    ns.Daylight.SetOwn("xp.enabled", false)
    settle()
    none(token .. ", " .. pick .. ", on again, with Daylight UI's data texts and experience bar")
    T.eq(PW.text(DUI.DB.General().accent), PW.text(general.accent), "the pick is as it was")
    T.eq(PW.text(DUI.DB.General().accentColor), PW.text(general.accentColor))
    T.eq(PW.text(DUI.DB.General().accentGradient), PW.text(general.accentGradient))
end

T.test("accent: a mage with a color of their own", function() drill("MAGE", "custom") end)
T.test("accent: a hunter with a gradient of their own", function() drill("HUNTER", "customGradient") end)

-- == One thing at a time ==

local function light()
    local DUI, ns = stub.LoadPlugin({ module = true })
    class("MAGE")
    PICKS.custom(DUI)
    settle()
    return DUI, ns
end

local function same(got, want, what)
    for i = 1, 3 do T.truthy(type(got[i]) == "number" and math.abs(got[i] - want[i]) < 0.001, what .. ", part " .. i .. ": " .. tostring(got[i])) end
end

T.test("accent: every way Daylight UI asks for it answers PenUltimate UI's own accent, for the class there is", function()
    local DUI, ns = light()
    local S = DUI.Style
    for token in pairs(CLASSES) do
        ns.Daylight.SetOwn("enabled", false)
        class(token)
        ns.Daylight.SetOwn("enabled", true)
        local mine = ns.Style.Accent()
        same(mine, { ns.API.ClassColor(token) }, token)
        for _, name in ipairs({ "Accent", "AccentAt", "SplashAt" }) do same({ S[name](0.3) }, mine, token .. " " .. name) end
        same({ ns.API.Accent() }, mine, token .. " API.Accent")
        T.isnil(S.AccentSweep())
        T.isnil((S.AccentPair()))
        same(ns.Daylight.ClassAccent(token), mine, token .. " in a preview")
    end
end)

T.test("accent: Daylight UI's words in it read on PenUltimate UI's grounds, and its lines keep the class color", function()
    local DUI, ns = light()
    local S, N = DUI.Style, ns.Style
    ns.Daylight.SetOwn("enabled", false)
    rawset(_G, "UnitClass", function() return "Shaman", "SHAMAN" end)
    ns.Daylight.SetOwn("enabled", true)
    local fs = CreateFrame("Frame"):CreateFontString()
    for _, p in ipairs(ns.Palette.Choices()) do
        ns.Palette.Choose(p[1])
        settle()
        local function reads(what, ...)
            for _, g in ipairs(N.HeaderGrounds(N.COMIC.panel)) do T.truthy(N.Contrast({ ... }, g) >= N.TEXT_READS, p[1] .. ": " .. what) end
        end
        reads("Pop", S.Pop())
        S.InkText(fs, "pop")
        reads("InkText", fs:GetTextColor())
        S.PaintAccentText(fs, "Westfall")
        reads("PaintAccentText", fs:GetTextColor())
        T.eq(fs:GetText(), "Westfall")
        same({ S.Accent() }, { ns.API.ClassColor("SHAMAN") }, p[1] .. ": Accent")
    end
    S.InkText(fs, "VALUE")
    same({ fs:GetTextColor() }, S.INK.VALUE, "another ink")
end)

T.test("accent: words Daylight UI colors with the accent itself read too, and other colors stay", function()
    local DUI, ns = stub.LoadPlugin({ module = true, tooltip = true, bags = true, quests = true })
    ns.Daylight.SetOwn("enabled", false)
    rawset(_G, "UnitClass", function() return "Shaman", "SHAMAN" end)
    ns.Daylight.SetOwn("enabled", true)
    settle()
    local S, N, OTHER = DUI.Style, ns.Style, { 0.2, 0.3, 0.4 }
    local words = N.AccentWords()
    T.truthy(N.Contrast({ S.Accent() }, N.COMIC.panel) < N.TEXT_READS, "a color that needs it")
    T.eq(DUI.Win.Parts.Hex({ S.Accent() }), "|cff" .. N.ToHex(words):sub(2):lower())
    T.eq(DUI.Win.Parts.Hex(OTHER), "|cff" .. N.ToHex(OTHER):sub(2):lower())

    local P, tip = DUI:GetModule("Tooltip").ns.RichPanel, CreateFrame("GameTooltip", nil, UIParent, "GameTooltipTemplate")
    local card = P.For(tip)
    P.Begin(card, "plain", { { 1, 0, 0 }, { 1, 0.4, 0.3 } })
    local function last() return card.items[#card.items] end
    P.Text(card, "Click to open", { S.Accent() })
    same({ last().fs:GetTextColor() }, words, "a hint")
    P.Section(card, "Drops")
    same({ last().fs:GetTextColor() }, words, "a heading")
    P.Row(card, "Item level", "20", { S.Accent() }, OTHER)
    same({ last().value:GetTextColor() }, words, "a value")
    same({ last().label:GetTextColor() }, OTHER, "its label")

    local fs, bag = CreateFrame("Frame"):CreateFontString(), CreateFrame("Frame")
    DUI:GetModule("Quests").ns.Look.PaintText(fs, { c = { zoneMode = "accent" } }, "zone", "Westfall")
    same({ fs:GetTextColor() }, words, "a zone in the tracker")
    bag.text, bag.count, bag.rule, bag.chev = fs, bag:CreateFontString(), bag:CreateTexture(), bag:CreateTexture()
    bag.name, bag.key, bag.hover = "Food", "food", true
    fs:SetTextColor(1, 1, 1)
    DUI:GetModule("Bags").ns.Layout.PaintHeading(bag, false)
    same({ fs:GetTextColor() }, words, "a bag heading under the pointer")
    ns.Daylight.SetOwn("enabled", false)
    T.eq(DUI.Win.Parts.Hex({ ns.API.ClassColor("SHAMAN") }), "|cff" .. N.ToHex({ ns.API.ClassColor("SHAMAN") }):sub(2):lower(), "off: Daylight UI's own")
end)

T.test("accent: a class that cannot be read leaves Daylight UI's own answer", function()
    local DUI, ns = light()
    ns.Daylight.SetOwn("enabled", false)
    rawset(_G, "UnitClass", function() return nil end)
    ns.Daylight.SetOwn("enabled", true)
    T.truthy(ns.Daylight.AccentHeld())
    same({ DUI.Style.Accent() }, { 1, 0, 1 }, "Accent")
end)

T.test("accent: a switch in a fight repaints once, after it", function()
    local DUI, ns = light()
    local count = repaints(DUI)
    stub.EnterCombat()
    ns.Daylight.SetOwn("enabled", false)
    settle()
    T.eq(count(), 0, "in the fight")
    stub.LeaveCombat()
    settle()
    T.eq(count(), 1, "after it")
    ns.Daylight.SetOwn("windows.enabled", true)
    settle()
    T.eq(count(), 0, "another switch of PenUltimate UI's repaints nothing")
end)

T.test("accent: a Daylight UI without one of the functions keeps its own accent whole, and PenUltimate UI says so", function()
    local said
    local DUI, ns = stub.LoadPlugin({ module = true, login = false, after = function(DUI) DUI.Style.SplashAt = nil end })
    class("MAGE")
    ns.Say = function(text) said = text end
    PICKS.custom(DUI)
    stub.FireEvent("PLAYER_LOGIN")
    settle()
    T.falsy(ns.Daylight.AccentHeld())
    same({ DUI.Style.Accent() }, { 1, 0, 1 }, "Accent")
    T.truthy(said and said:find("its accent color", 1, true), tostring(said))
end)

-- Each row that picks the accent or serves it alone: its state now, and its tooltip.
local function rows(DUI)
    local O, out = DUI.Options, {}
    for id, page in O.Pages() do
        for _, group in ipairs(page.groups) do
            for _, item in ipairs(group.items) do
                local key = type(item.key) == "string" and item.key or ""
                if key:find("gradientBorder$") or id == "appearance" and key:find("^accent") then
                    out[#out + 1] = { id .. " " .. key, O.IsDisabled(page, item) and "gray" or "live", O.Desc(page, item) or "" }
                end
            end
        end
    end
    return out
end

T.test("accent: Daylight UI's rows for it are gray and say why, and are its own again with PenUltimate UI off", function()
    local DUI, ns = PW.fresh({ tooltip = true })
    settle()
    DUI:Set("general", "accent", "classGradient")
    settle()
    local list = rows(DUI)
    T.truthy(#list > 20, "fixture: rows " .. #list)
    for _, r in ipairs(list) do
        T.eq(r[2], "gray", r[1])
        T.truthy(r[3]:find("PenUltimate UI", 1, true), r[1] .. " says why: " .. r[3])
    end
    ns.Daylight.SetOwn("enabled", false)
    settle()
    local live = {}
    for _, r in ipairs(rows(DUI)) do
        T.falsy(r[3]:find("While PenUltimate UI", 1, true), r[1])
        live[r[1]] = r[2]
    end
    T.eq(live["appearance accent"], "live")
    T.eq(live["appearance gradientBorder"], "live")
    T.eq(live["appearance accentSoftness"], "live")
end)
