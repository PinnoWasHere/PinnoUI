local stub = require("stub")

-- The action bars' own looks (Study 071; PenUltimateUI/ActionBars/ActionKeys.lua, Daylight.ActionBars.SetKeys) on the real Daylight UI action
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

T.test("action keys: a comic page is inked panels with a white line and a gold tag, on a ground of its own in a white frame", function()
    local _, ns, AB = load("page")
    local C, btn, st = ns.Style.COMIC, first(AB)
    T.truthy(st.shapeOuter:GetTexture():find("KeyBox.tga", 1, true), "square")
    T.near(offset(btn.icon, 4), 0, 1e-6, "the picture is no wider")
    near(st.shapeOuter, C.white, "line")
    near(st.shapeBand, C.ink, "ink")
    T.truthy(st.shapeBand:IsShown())
    local _, K = ns.ActionBars.Keys()
    T.eq(K.tag[1], C.gold[1])
    local L = AB.Skin.LookFor("main")
    T.eq(L.back, true)
    for i = 1, 3 do T.eq(L.backColor[i], ns.Style.SHEET.raised[i], "the windows' raised blue") end
    T.eq(ns.ActionBars.BorderState(), "on")
    local v = ns.ActionBars.PanelBorder()
    T.eq(v.color, C.ink)
    T.eq(v.keyline.color[1], 1)
    T.truthy(v.shadow.y < 0, "a shadow under the page")
    T.eq(AB.Skin.LookFor("cdm").back, false)
    T.isnil(ns.ActionBars.CooldownKeys(), "the Cooldown Manager keeps the shared look")
end)

T.test("action keys: a comic page has its own color and opacity, whatever the other looks' panel is set to", function()
    local _, ns, AB = load("page")
    ns.mod.db.actionbars.panelAlpha = 0
    ns.ActionBars.Apply()
    stub.RunTimers()
    T.eq(AB.Skin.LookFor("main").backColor[4], 1, "still there with the panels off")
    ns.mod.db.actionbars.pageColor, ns.mod.db.actionbars.pageAlpha = { 0.1, 0.2, 0.3 }, 0.5
    ns.ActionBars.Apply()
    stub.RunTimers()
    local c = AB.Skin.LookFor("main").backColor
    T.eq(c[1], 0.1)
    T.eq(c[4], 0.5)
end)

T.test("action keys: a plain button is an ink border at the player's size that lights up, its paper tag in the very corner", function()
    local _, ns, AB = load("plain")
    local C, btn, st = ns.Style.COMIC, first(AB)
    near(st.shapeOuter, C.ink, "border")
    T.falsy(st.shapeBand:IsShown(), "no second line")
    local _, _, _, x = st.shapeBg:GetPoint(1)
    T.near(x, ns.Geometry.Px(btn, ns.Get("actionbars.borderSize")), 1e-6, "as wide as set")
    local _, K = ns.ActionBars.Keys()
    for i = 1, 3 do T.eq(K.tag[i], C.paper[i], "paper") end
    local _, _, _, _, y = st.key:GetPoint(1)
    T.near(y, 0, 1e-6, "from the button's corner")
    st.proc = true
    AB.Skin.PaintBorder(btn, st)
    near(st.shapeOuter, C.gold, "lit")
    ns.mod.db.actionbars.tagColor = { 1, 0, 0 }
    T.eq(select(2, ns.ActionBars.Keys()).tag[2], 0, "the player's tag color")
end)

T.test("action keys: each look follows the last, and off gives Daylight UI's button back", function()
    local DUI, ns, AB = load()
    local btn, st = first(AB)
    for _, style in ipairs({ "cut", "page", "lean", "plain", "lean" }) do
        ns.mod.db.actionbars.style = style
        ns.ActionBars.Apply()
        stub.RunTimers()
        T.truthy(st.shape, style)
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
    local _, ns, AB = load()
    local _, st = first(AB)
    ns.mod.db.actionbars.enabled = false
    ns.ActionBars.Apply()
    stub.RunTimers()
    stub.EnterCombat()
    ns.mod.db.actionbars.enabled = true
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

local PIECES = { "shapeMask", "shapeHole", "shapeShadow", "shapeOuter", "shapeBand", "shapeBg" }

-- All that shows of button btn with pieces st, as text.
local function seen(btn, st)
    local out = {}
    local function add(name, t)
        local l = { name }
        local function put(...) for i = 1, select("#", ...) do
            local v = select(i, ...)
            l[#l + 1] = type(v) == "number" and ("%.3f"):format(v) or type(v) == "table" and (v == btn and "btn" or v == btn.icon and "icon" or "other") or tostring(v)
        end end
        if t.GetTexture then put(t:GetTexture()) end
        if t.GetVertexColor then put(t:GetVertexColor()) end
        if t.GetTexCoord then put(t:GetTexCoord()) end
        if t.GetBlendMode then put(t:GetBlendMode()) end
        if t.GetFont then put(t:GetFont()) put(t:GetTextColor()) end
        put(t:IsShown(), t:GetAlpha())
        for i = 1, t:GetNumPoints() do put(t:GetPoint(i)) end
        for i = 1, 4 do put(offset(t, i)) end
        out[#out + 1] = table.concat(l, " ")
    end
    for _, k in ipairs(PIECES) do add(k, st[k]) end
    add("icon", btn.icon) add("shade", st.shade) add("key", st.key) add("sweep", btn.cooldown) add("count", btn.Count)
    return table.concat(out, "\n")
end

local STEPS = {
    { "general", "sounds", false }, { "general", "font", "archivo" }, { "general", "fontScale", 1.2 }, { "general", "shadowAlpha", 0.2 },
    { "general", "borderColor", "accent" }, { "general", "glow", "neon" }, { "general", "glow", "off" },
    { "general", "scale", 1.3 }, { "ActionBars", "look.zoom", 0.2 }, { "ActionBars", "look.shadow", false }, { "ActionBars", "look.shadow", true },
    { "ActionBars", "look.keybindSize", 14 }, { "ActionBars", "look.countX", 4 }, { "ActionBars", "bars.main.size", 52 }, { "ActionBars", "bars.main.height", 60 },
}

T.test("action keys: a button that keeps its shape looks as one shaped again, after each setting", function()
    local function run(again)
        local DUI, ns, AB = load()
        if again then ns.ActionKeys.Stands = function() return false end end
        local btn, st = first(AB)
        local out = {}
        for i, s in ipairs(STEPS) do
            DUI:Set(s[1], s[2], s[3])
            for _ = 1, 4 do stub.RunTimers() end
            out[i] = seen(btn, st)
        end
        return out
    end
    local kept, again = run(false), run(true)
    local moved = 0
    for i, s in ipairs(STEPS) do
        T.eq(kept[i], again[i], s[2] .. " " .. tostring(s[3]))
        if i > 1 and kept[i] ~= kept[i - 1] then moved = moved + 1 end
    end
    T.truthy(moved >= 6, "fixture: the settings show on the button, " .. moved)
end)

T.test("action keys: a General setting leaves every button's shape alone, and a new size gives it another", function()
    local DUI, _, AB = load()
    local n = 0
    for _, list in pairs(AB.Bars.buttons) do
        for _, btn in ipairs(list) do
            local st = AB.Skin.GetParts(btn)
            for _, k in ipairs(st and st.shape and PIECES or {}) do
                local set, clear = st[k].SetTexture, st[k].ClearAllPoints
                st[k].SetTexture = function(...) n = n + 1 return set(...) end
                st[k].ClearAllPoints = function(...) n = n + 1 return clear(...) end
            end
        end
    end
    for _, s in ipairs({ { "font", "archivo" }, { "shadowAlpha", 0.2 }, { "gradients.colors.MANA", { lo = { 0, 0, 1 }, hi = { 1, 0, 0 } } } }) do
        DUI:Set("general", s[1], s[2])
        for _ = 1, 4 do stub.RunTimers() end
        T.eq(n, 0, s[1])
    end
    first(AB):SetSize(44, 44)
    AB.Bars.SkinAll()
    T.truthy(n > 0, "a new size")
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
    wear("plain", false)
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
