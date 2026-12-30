local stub = require("stub")

-- The action bars' own looks (Study 071; PinnoUI/ActionBars/ActionKeys.lua, Daylight.ActionBars.SetKeys) on the real Daylight UI action
-- bars module.

local function load(style, class)
    local DUI, ns = stub.LoadPlugin({ module = true, actionbars = true,
        before = function() stub.SetUnits({ player = { name = "Me", class = class or "MAGE", friend = true } }) end })
    stub.RunTimers()
    if style then ns.mod.db.actionbars.style = style end
    ns.mod.db.actionbars.enabled = true
    ns.ActionBars.Apply()
    stub.RunTimers()
    return DUI, ns, stub.actionbars
end

local function first(AB, key)
    local btn = AB.Bars.buttons[key or "main"][1]
    return btn, AB.Skin.GetParts(btn)
end

local function near(t, c, msg)
    local r, g, b = t:GetVertexColor()
    for i, v in ipairs({ r, g, b }) do T.near(v, c[i], 1e-3, msg) end
end

local function offset(t, i) return ((rawget(t, "__vertexOffsets") or {})[i] or { 0 })[1] end

T.test("action keys: leaning keys is the default, on every bar, and not on the Cooldown Manager", function()
    local _, ns, AB = load()
    T.eq(ns.DEFAULTS.actionbars.style, "lean")
    local function art(btn) return ns.Media.Nearest(ns.Media.KEYS.lean, 1.2 * btn:GetWidth() / ns.Geometry.Px(btn, 1)) end
    for _, key in ipairs({ "main", "bar2", "pet", "stance" }) do
        local btn, st = first(AB, key)
        if btn and st then
            T.eq(st.shapeOuter:GetTexture(), art(btn).file, key)
            T.truthy(st.shapeOuter:IsShown(), key)
        end
    end
    T.eq(AB.Skin.LookFor("cdm").shape, "square")
    T.eq(AB.Skin.LookFor(nil).shape, "square")
    T.eq(AB.Skin.LookFor("cdm").borderStyle, "flat", "the shared look keeps the ink border")
end)

T.test("action keys: a white line with ink inside it, the picture as wide as the shape", function()
    local _, ns, AB = load()
    local btn, st = first(AB)
    near(st.shapeOuter, ns.Style.COMIC.white, "line")
    near(st.shapeBand, ns.Style.COMIC.ink, "ink")
    local wide = btn:GetWidth() * ns.Style.KEYS.lean.wide
    T.near(offset(btn.icon, 1), -wide, 1e-6)
    T.near(offset(btn.icon, 4), wide, 1e-6)
    local _, _, _, x = st.shapeOuter:GetPoint(1)
    T.near(x, -wide, 1e-6)
    local _, _, _, band = st.shapeBand:GetPoint(1)
    T.near(band - x, ns.Geometry.Px(btn, 2), 1e-6, "the ink starts inside the line")
end)

T.test("action keys: a proc turns the line gold and the ink stays", function()
    local _, ns, AB = load()
    local btn, st = first(AB)
    st.proc = true
    AB.Skin.PaintBorder(btn, st)
    near(st.shapeOuter, ns.Style.COMIC.gold, "lit")
    near(st.shapeBand, ns.Style.COMIC.ink, "ink")
    st.proc = false
    AB.Skin.PaintBorder(btn, st)
    near(st.shapeOuter, ns.Style.COMIC.white, "at rest")
end)

T.test("action keys: the key's color follows its setting and no key has no tag", function()
    local _, ns, AB = load()
    local btn, st = first(AB)
    btn.HotKey:SetText("Q")
    AB.Skin.UpdateKey(btn)
    local tags = {}
    for _, r in ipairs({ st.key:GetParent():GetRegions() }) do
        local at = r ~= st.key and select(2, r:GetPoint(1))
        if at == st.key then tags[#tags + 1] = r end
    end
    T.eq(#tags, 1, "one tag on the key")
    T.truthy(tags[1]:IsShown())
    near(tags[1], ns.Style.COMIC.gold)
    local _, _, _, _, y = st.key:GetPoint(1)
    T.near(y, -ns.Geometry.Px(btn, 2), 1e-6, "in the corner, under the white line")
    local slope = 2 * btn:GetWidth() * ns.Style.KEYS.lean.wide / btn:GetHeight()
    local _, size = st.key:GetFont()
    T.near(offset(tags[1], 1) - offset(tags[1], 2), slope * size, 1e-6, "its left side runs with the button's")
    btn.HotKey:SetText("")
    AB.Skin.UpdateKey(btn)
    T.falsy(tags[1]:IsShown())
end)

T.test("action keys: cut corners has its own art and a gold tag, and does not widen the picture", function()
    local _, ns, AB = load("cut")
    local btn, st = first(AB)
    T.truthy(st.shapeOuter:GetTexture():find("KeyCut-", 1, true))
    T.near(offset(btn.icon, 4), 0, 1e-6)
    T.eq(select(2, ns.ActionBars.Keys()).tag[1], ns.Style.COMIC.gold[1])
end)

T.test("action keys: a comic page is square buttons on an ink panel with a white frame", function()
    local _, ns, AB = load("page")
    local _, st = first(AB)
    T.isnil(st.shape, "no shape")
    local L = AB.Skin.LookFor("main")
    T.eq(L.back, true)
    T.eq(L.backColor[4], 1)
    T.eq(ns.ActionBars.BorderState(), "on")
    T.eq(ns.ActionBars.PanelBorder().color[1], 1)
    T.eq(AB.Skin.LookFor("cdm").back, false)
end)

T.test("action keys: each look follows the last, and off gives Daylight UI's button back", function()
    local DUI, ns, AB = load()
    local btn, st = first(AB)
    for _, style in ipairs({ "cut", "page", "lean", "plain", "lean" }) do
        ns.mod.db.actionbars.style = style
        ns.ActionBars.Apply()
        stub.RunTimers()
        T.eq(st.shape ~= nil, style == "lean" or style == "cut", style)
        T.eq(offset(btn.icon, 4) > 0, style == "lean", style)
    end
    ns.mod.db.actionbars.enabled = false
    ns.ActionBars.Apply()
    stub.RunTimers()
    T.isnil(st.shape)
    T.eq(offset(btn.icon, 1), 0)
    T.eq(select(2, btn.cooldown:GetPoint(1)), btn.icon, "the sweep is on the icon again")
    T.eq(DUI:Get("ActionBars", "look.borderStyle"), "daylight")
    T.eq(AB.Skin.LookFor("main").shape, "square")
end)

T.test("action keys: a fight waits, then the look goes on", function()
    local _, ns, AB = load("plain")
    local _, st = first(AB)
    stub.EnterCombat()
    ns.mod.db.actionbars.style = "lean"
    ns.ActionBars.Apply()
    T.isnil(st.shape, "nothing changes in the fight")
    stub.LeaveCombat()
    stub.RunTimers()
    T.truthy(st.shape, "dressed after it")
end)

T.test("action keys: a redraw draws a tag again only when its look changed", function()
    local _, ns, AB = load()
    local _, st = first(AB)
    local angled, count = ns.Render.Angled, 0
    ns.Render.Angled = function(...) count = count + 1 return angled(...) end
    AB.Bars.SkinAll()
    stub.RunTimers()
    T.eq(count, 0, "nothing changed")
    ns.mod.db.actionbars.tagColor = { 0.1, 0.2, 0.3 }
    ns.ActionBars.Apply()
    AB.Bars.SkinAll()
    stub.RunTimers()
    ns.Render.Angled = angled
    T.truthy(count > 0, "a new color")
    local found
    for _, t in ipairs({ st.key:GetParent():GetRegions() }) do
        local r, g, b = 0, 0, 0
        if t.GetVertexColor then r, g, b = t:GetVertexColor() end
        found = found or (math.abs(r - 0.1) + math.abs(g - 0.2) + math.abs(b - 0.3) < 1e-3)
    end
    T.truthy(found, "the tag has it")
end)

T.test("action keys: a count whose place the game hides still moves in from the leaning corner", function()
    local _, ns, AB = load("plain")
    local btn = first(AB)
    btn.Count.GetPoint = function() return stub.Secret("BOTTOMRIGHT"), btn, stub.Secret("BOTTOMRIGHT"), stub.Secret(-2), stub.Secret(3) end
    ns.mod.db.actionbars.style = "lean"
    ns.ActionBars.Apply()
    stub.RunTimers()
    btn.Count.GetPoint = nil
    local L, W = AB.Skin.LookFor("main"), btn:GetWidth()
    local point, at, _, x, y = btn.Count:GetPoint(1)
    T.eq(point, "BOTTOMRIGHT")
    T.eq(at, btn)
    T.near(x, -2 + L.countX - W * ns.Style.KEYS.lean.count, 1e-6)
    T.near(y, 3 + L.countY, 1e-6)
end)

-- == The totem bar ==

-- A shaman's totem bar, with what Daylight UI's fake game leaves out of it: the recall button, the game's frame over both end buttons
-- (MultiCastActionBarFrame.xml), and the open list with its two arrows. The list's first button is the "no totem" choice.
local function totemBar()
    local ABW = require("abworld")
    local function dressed(name, size, parent)
        local b = _G[name] or CreateFrame("Button", name, parent)
        b:SetSize(size, size)
        b.icon = b.icon or b:CreateTexture()
        for _, k in ipairs({ "Normal", "Highlight", "Pushed", "Checked" }) do
            local tex = b:CreateTexture()
            b["Get" .. k .. "Texture"] = function() return tex end
        end
        return b
    end
    local DUI, ns = stub.LoadPlugin({ module = true, actionbars = true, before = function()
        ABW.world()
        for _, name in ipairs({ "MultiCastSummonSpellButton", "MultiCastRecallSpellButton" }) do
            local b = dressed(name, 30, MultiCastActionBarFrame)
            _G[name .. "Highlight"] = b:CreateTexture()
        end
        for i = 1, 2 do dressed("MultiCastFlyoutButton" .. i, 24, MultiCastFlyoutFrame).icon:SetTexture(i == 1 and 310727 or 136052) end
        for _, which in ipairs({ "Open", "Close" }) do
            CreateFrame("Button", "MultiCastFlyoutFrame" .. which .. "Button", MultiCastFlyoutFrame):SetSize(28, 18)
        end
        stub.SetUnits({ player = { name = "Me", class = "SHAMAN", friend = true } })
    end })
    stub.SetScreen(2560, 1440, 0.64)
    stub.RunTimers()
    local AB = stub.actionbars
    AB.Totems.Apply()
    local function wear(style, on)
        ns.mod.db.actionbars.style, ns.mod.db.actionbars.enabled = style, on
        ns.ActionBars.Apply()
        stub.RunTimers()
    end
    return ns, AB, wear, DUI
end

local ENDS = { "MultiCastSummonSpellButton", "MultiCastRecallSpellButton" }
local ALL = { ENDS[1], ENDS[2], "MultiCastActionButton1", "MultiCastActionButton4", "MultiCastFlyoutButton1", "MultiCastFlyoutButton2" }

T.test("action keys: every totem bar button leans, with no dark frame over the end buttons and no shade at the edges", function()
    local ns, AB, wear = totemBar()
    wear("lean", true)
    for _, name in ipairs(ALL) do
        local st = AB.Skin.GetParts(_G[name])
        T.truthy(st and st.shapeOuter:GetTexture():find("KeyLean-", 1, true), name)
        T.falsy(st.shade:IsShown(), name .. "'s shade")
    end
    for _, name in ipairs(ENDS) do T.eq(_G[name .. "Highlight"]:GetAlpha(), 0, name) end
    T.truthy(select(2, first(AB)).shade:IsShown(), "the action bars keep theirs")
    wear("cut", true)
    for _, name in ipairs(ALL) do
        T.truthy(AB.Skin.GetParts(_G[name]).shapeOuter:GetTexture():find("KeyCut-", 1, true), name .. " follows the look")
    end
    wear("cut", false)
    for _, name in ipairs(ALL) do
        T.isnil(AB.Skin.GetParts(_G[name]).shape, name .. " is Daylight UI's again")
        T.truthy(AB.Skin.GetParts(_G[name]).shade:IsShown(), name)
    end
    for _, name in ipairs(ENDS) do T.eq(_G[name .. "Highlight"]:GetAlpha(), 1, name) end
end)

T.test("action keys: the list's empty choice is a whole button", function()
    local _, AB, wear = totemBar()
    local st = AB.Skin.GetParts(MultiCastFlyoutButton1)
    wear("plain", true)
    T.near(st.egB, AB.Skin.EMPTY_ALPHA, 1e-6, "Daylight UI's is see-through")
    wear("lean", true)
    T.eq(st.egB, 1)
    T.eq(MultiCastFlyoutButton1.icon:GetAlpha(), 0, "and shows no picture")
    T.near(AB.Skin.EMPTY_ALPHA, 0.45, 1e-6, "for the totem bar alone")
end)

T.test("action keys: the arrow tabs are plates in the bar's lines, and Daylight UI's again when off", function()
    local ns, AB, wear, DUI = totemBar()
    local tabs = { AB.Totems.chevrons.Open.tab, AB.Totems.chevrons.Close.tab }
    local function drawn(tab)
        for _, r in ipairs({ tab:GetRegions() }) do
            local c = ns.Style.COMIC.button.fill
            local x, y, z = r:GetVertexColor()
            if r:IsShown() and math.abs((x or 0) - c[1]) + math.abs((y or 0) - c[2]) + math.abs((z or 0) - c[3]) < 1e-3 then return true end
        end
        return false
    end
    for i, tab in ipairs(tabs) do T.falsy(drawn(tab), "none before the look, " .. i) end
    for _, on in ipairs({ true, false, true }) do
        wear("lean", on)
        for i, tab in ipairs(tabs) do
            T.eq(DUI.Style.GetShell(tab):GetAlpha(), on and 0 or 1, "Daylight UI's box " .. i)
            T.eq(drawn(tab), on, "the plate " .. i)
        end
    end
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)
