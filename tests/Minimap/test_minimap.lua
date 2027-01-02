local stub = require("stub")
require("former_look").Use()

-- PenUltimate UI's minimap (PenUltimateUI/Minimap/Minimap.lua, Study 035) on Daylight UI's real info panel and the
-- game's minimap world: its switch, the three holds and their release, the box hidden by drawing,
-- the strip with Daylight UI's slots, their styling, the dividers and the friends click in a
-- fight. The fake game lays nothing out, so rects read nil here.

local HELD = { "map.size", "map.shape", "data.enabled" }

local function load()
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, before = function()
        require("panelworld").world()
        stub.SetUnits({ player = { name = "Me", class = "SHAMAN", friend = true } })
    end })
    stub.SetScreen(5120, 1440, 0.64)
    stub.RunTimers()
    return DUI, ns
end

local function values(DUI)
    local out = {}
    for _, path in ipairs(HELD) do out[path] = DUI.API.GetSetting("InfoPanel", path) end
    return out
end

local function holders(DUI)
    local n = 0
    for _, path in ipairs(HELD) do if DUI.APIReport.HeldBy("InfoPanel", path) ~= nil then n = n + 1 end end
    return n
end

local function switch(ns, on)
    ns.mod.db.minimap.enabled = on
    ns.Minimap.Apply()
    stub.RunTimers()
end

local function box(DUI)
    local parts = DUI.API.Parts(DUI.API.GetMoverFrame("infopanel"))
    return { body = parts.body, meterBox = parts.meterBox, dataBox = parts.dataBox,
        arrow = DUI.Style.GetShell(parts.arrow) }
end

-- The fake game runs no OnSizeChanged: a resize runs the strip's script (Daylight UI's layout,
-- then PenUltimate UI's dividers) as the client would.
local function resize(f, w)
    f:SetWidth(w)
    local run = f:GetScript("OnSizeChanged")
    if run then run(f, w, f:GetHeight()) end
    stub.RunTimers()
end

local function slotKeys(ns)
    local out = {}
    for _, s in ipairs(ns.Minimap.Slots()) do out[#out + 1] = s.key end
    return table.concat(out, ",")
end

T.test("minimap: off holds nothing and draws nothing", function()
    local DUI, ns = load()
    local before = values(DUI)
    ns.Minimap.Apply()
    T.eq(ns.Minimap.State(), "off")
    T.eq(holders(DUI), 0)
    T.deq(values(DUI), before)
    T.falsy(ns.Minimap.Frames().strip, "no frame made")
end)

T.test("minimap: on holds its default size, square and the strip off, all PenUltimate UI's; off gives each back", function()
    local DUI, ns = load()
    local before = values(DUI)
    T.eq(before["map.size"], 226, "fixture: Daylight UI's default size")
    switch(ns, true)
    T.eq(ns.Minimap.State(), "on")
    T.eq(values(DUI)["map.size"], ns.DEFAULTS.minimap.size)
    T.eq(values(DUI)["map.shape"], "square")
    T.eq(values(DUI)["data.enabled"], false)
    T.eq(holders(DUI), 3)
    for _, path in ipairs(HELD) do T.eq(DUI.APIReport.HeldBy("InfoPanel", path), "PenUltimate UI", path) end
    local records = 0
    for _, list in pairs(_G.DaylightUIDB.pluginHolds or {}) do
        for _, h in pairs(list) do
            if h.scope == "InfoPanel" and not tostring(h.path):find("%.enabled$") or h.path == "data.enabled" then
                T.falsy(tostring(h.path):find("frameStyle", 1, true), "no look setting held: " .. tostring(h.path))
                records = records + 1
            end
        end
    end
    T.eq(records, 3, "three info panel hold records, no more")
    switch(ns, false)
    T.eq(ns.Minimap.State(), "off")
    T.eq(holders(DUI), 0)
    T.deq(values(DUI), before, "every value back")
end)

T.test("minimap: PenUltimate UI off gives everything back, on takes it again", function()
    local DUI, ns = load()
    local before = values(DUI)
    switch(ns, true)
    ns.mod.db.enabled = false
    ns.Minimap.Apply()
    T.deq(values(DUI), before)
    T.falsy(ns.Minimap.Frames().strip:IsShown())
    ns.mod.db.enabled = true
    ns.Minimap.Apply()
    T.eq(values(DUI)["map.size"], ns.DEFAULTS.minimap.size)
end)

T.test("minimap: the box round the map stays hidden through Daylight UI's own ShowBoxes, unwrapped", function()
    local DUI, ns = load()
    local Panel = DUI:GetModule("InfoPanel").ns.Panel
    local showBoxes = Panel.ShowBoxes
    local was = {}
    for name, s in pairs(box(DUI)) do was[name] = s:IsShown() end
    T.truthy(was.body, "fixture: the body's shell shows")
    switch(ns, true)
    for name, s in pairs(box(DUI)) do T.falsy(s:IsShown(), name .. " hidden") end
    Panel.ShowBoxes()
    DUI:Set("InfoPanel", "meter.enabled", DUI:Get("InfoPanel", "meter.enabled"))
    stub.RunTimers()
    for name, s in pairs(box(DUI)) do T.falsy(s:IsShown(), name .. " hidden after Daylight UI shows it") end
    T.eq(Panel.ShowBoxes, showBoxes, "Daylight UI's function is not wrapped")
    switch(ns, false)
    for name, s in pairs(box(DUI)) do T.eq(s:IsShown(), was[name], name .. " back as found") end
end)

T.test("minimap: Daylight UI's four slots on PenUltimate UI's strip, one data panel across offs and ons", function()
    local DUI, ns = load()
    switch(ns, true)
    local F = ns.Minimap.Frames()
    T.truthy(F.strip:IsShown() and F.ring:IsShown() and F.shade:IsShown(), "strip, border and shadow shown")
    T.truthy(F.strip.housing and F.ring.housing and F.shade.housing, "each drawn through Render.Housing")
    T.eq(slotKeys(ns), "gold,friends,guild,played")
    switch(ns, false)
    switch(ns, true)
    local order, all = DUI.APIReport.DataPanels()
    T.eq(#order, 1, "registered once")
    T.truthy(all["PenUltimateUI:minimap"], "under PenUltimate UI's one key")
    T.eq(slotKeys(ns), "gold,friends,guild,played")
end)

T.test("minimap: the strip hangs under the map at the gap, as wide, at its height", function()
    local _, ns = load()
    switch(ns, true)
    local strip, ring = ns.Minimap.Frames().strip, ns.Minimap.Frames().ring
    local px = ns.Geometry.Px(strip, 1)
    local p = strip.__points
    T.eq(p[1][1], "TOPLEFT")
    T.eq(p[1][2], _G.Minimap)
    T.eq(p[1][3], "BOTTOMLEFT")
    T.truthy(math.abs(p[1][5] + ns.DEFAULTS.minimap.gap * px) < 1e-6, "its gap under the map")
    T.eq(p[2][1], "TOPRIGHT")
    T.eq(p[2][3], "BOTTOMRIGHT")
    T.truthy(math.abs(strip:GetHeight() - 24 * px) < 1e-6, "24 px high")
    T.eq(ring.__points[1][2], _G.Minimap, "the border on the map")
    ns.mod.db.minimap.gap, ns.mod.db.minimap.height = 10, 30
    ns.Minimap.Apply()
    T.truthy(math.abs(strip.__points[1][5] + 10 * px) < 1e-6, "the gap setting")
    T.truthy(math.abs(strip:GetHeight() - 30 * px) < 1e-6, "the height setting")
end)

T.test("minimap: slot text cream, centered, no color codes, the asked font and size, held without a ticker", function()
    local DUI, ns = load()
    switch(ns, true)
    local slots = ns.Minimap.Slots()
    T.eq(#slots, 4)
    local fs = slots[1].text
    local r, g, b = fs:GetTextColor()
    T.truthy(math.abs(r - 239 / 255) < 1e-3 and math.abs(g - 225 / 255) < 1e-3 and math.abs(b - 194 / 255) < 1e-3, "cream")
    T.eq(fs:GetJustifyH(), "CENTER")
    for _, s in ipairs(slots) do T.falsy(tostring(s.text:GetText()):find("|c", 1, true), s.key .. " has no codes") end

    -- Daylight UI writes its codes again in a layout, where no paint runs: they come out at once.

    slots[2].text:SetText("|cffaabbccFriends|r |cff112233 7|r")
    T.eq(slots[2].text:GetText(), "Friends  7")
    local strip = ns.Minimap.Frames().strip
    resize(strip, 321)
    for _, s in ipairs(slots) do T.falsy(tostring(s.text:GetText()):find("|c", 1, true), s.key .. " after a layout") end

    -- Daylight UI's own font writes skip our texts, so the font and size asked stay.

    -- (The fake game has no font families, so Render.Font lands on its fallback file here.)

    local file, size = fs:GetFont()
    T.truthy(math.abs(size - ns.Geometry.Px(fs, 16)) < 1e-6, "16 px: " .. tostring(size))
    DUI.Style.ApplyFont(fs)
    DUI:Set("InfoPanel", "map.coords.enabled", DUI:Get("InfoPanel", "map.coords.enabled"))
    stub.RunTimers()
    local file2, size2 = fs:GetFont()
    T.eq(file2, file, "the font stays")
    T.eq(size2, size, "the size stays")

    -- Off: Daylight UI's font comes back.

    switch(ns, false)
    local file3, size3 = fs:GetFont()
    T.truthy(file3 ~= file or size3 ~= size, "Daylight UI's font back on its text")
end)

T.test("minimap: three PenUltimate UI dividers at the slot edges; Daylight UI's at alpha 0 while on", function()
    local _, ns = load()
    switch(ns, true)
    local strip = ns.Minimap.Frames().strip
    resize(strip, 300)
    local slots = ns.Minimap.Slots()
    local mine, theirs = {}, {}
    for _, r in ipairs({ strip:GetRegions() }) do
        if r:GetObjectType() == "Texture" and r:GetDrawLayer() == "ARTWORK" then
            if r:GetAlpha() == 0 then theirs[#theirs + 1] = r elseif r:IsShown() then mine[#mine + 1] = r end
        end
    end
    T.eq(#mine, 3, "three dividers")
    T.truthy(#theirs >= 3, "Daylight UI's dividers hidden by alpha")
    local px = ns.Geometry.Px(strip, 1)
    local d = mine[1]
    T.eq(d.__points[1][2], slots[2], "at the second slot's left edge")
    T.truthy(math.abs(d.__points[1][5] + 5 * px) < 1e-6, "5 px inset")
    T.truthy(math.abs(d:GetWidth() - px) < 1e-6, "1 px wide")
    switch(ns, false)
    for _, t in ipairs(theirs) do T.eq(t:GetAlpha(), 1, "Daylight UI's divider back") end
end)

T.test("minimap: friends opens in a fight through PenUltimate UI's secure button over the slot", function()
    local _, ns = load()
    _G.QuickJoinToastButton = CreateFrame("Button", "QuickJoinToastButton", UIParent)
    local clicked = 0
    _G.SlashCmdList.PINNOTESTCLICK = function(rest) if rest == "QuickJoinToastButton" then clicked = clicked + 1 end end
    _G.SLASH_PINNOTESTCLICK1 = "/click"
    switch(ns, true)
    local b = ns.Minimap.Frames().keeper
    T.truthy(b, "made out of combat")
    T.falsy(b:IsShown(), "hidden out of combat: Daylight UI's own click stands")
    T.eq(b:GetAttribute("type1"), "macro")
    T.eq(b:GetAttribute("macrotext1"), "/click QuickJoinToastButton")
    local friends = ns.Minimap.FriendsSlot()
    T.truthy(friends, "the friends slot")
    friends.GetLeft = function() return 100 end
    friends.GetRight = function() return 160 end
    friends.GetBottom = function() return 400 end
    friends.GetTop = function() return 420 end
    stub.secure = true
    stub.EnterCombat()
    T.truthy(b:IsShown(), "laid over the slot for the fight")
    T.eq(b.slot, friends)
    stub.SecureClick(b, "LeftButton")
    T.eq(clicked, 1, "the click runs /click QuickJoinToastButton")
    local entered = false
    local enter = friends.enter
    friends.enter = function(s) entered = s == friends end
    b:GetScript("OnEnter")(b)
    T.truthy(entered, "hover is the slot's own (its tooltip)")
    friends.enter = enter
    stub.LeaveCombat()
    stub.secure = false
    T.falsy(b:IsShown(), "taken away when the fight ends")
    _G.SlashCmdList.PINNOTESTCLICK, _G.SLASH_PINNOTESTCLICK1 = nil, nil
end)

T.test("minimap: the player changing a held path ends the hold; the switch reads off", function()
    local DUI, ns = load()
    switch(ns, true)
    DUI:Set("InfoPanel", "map.size", 300)
    stub.RunTimers()
    T.eq(ns.Minimap.State(), "off")
    T.eq(ns.mod.db.minimap.enabled, false)
    T.eq(DUI.API.GetSetting("InfoPanel", "map.size"), 300, "theirs stands")
    T.eq(DUI.API.GetSetting("InfoPanel", "data.enabled"), true, "the rest given back")
    T.eq(holders(DUI), 0)
end)

T.test("minimap: a path another plugin holds refuses the whole hold and writes nothing", function()
    local DUI, ns = load()
    T.truthy(ns.API.For("Rival").Override("InfoPanel", "map.shape", "round"))
    switch(ns, true)
    T.eq(ns.Minimap.State(), "refused")
    T.eq(ns.mod.db.minimap.enabled, false)
    T.eq(DUI.API.GetSetting("InfoPanel", "map.size"), 226)
    T.eq(DUI.API.GetSetting("InfoPanel", "data.enabled"), true)
    for name, s in pairs(box(DUI)) do
        if name == "body" then T.truthy(s:IsShown(), "the box back") end
    end
end)

T.test("minimap: a switch in a fight waits for its end; the info panel off reads unavailable", function()
    local DUI, ns = load()
    stub.EnterCombat()
    switch(ns, true)
    T.eq(holders(DUI), 0, "nothing held in the fight")
    stub.LeaveCombat()
    T.eq(ns.Minimap.State(), "on", "applied at the fight's end")
    T.eq(holders(DUI), 3)

    local _, ns2 = stub.LoadPlugin({ module = true, infopanel = false })
    ns2.mod.db.minimap.enabled = true
    ns2.Minimap.Apply()
    T.eq(ns2.Minimap.State(), "unavailable")
end)

T.test("minimap: the Minimap page is listed", function()
    local _, ns = load()
    local listed = false
    for _, id in ipairs(ns.Workspace.Listed()) do if id == "minimap" then listed = true end end
    T.truthy(listed)
end)

-- The mail envelope, its colors, and Daylight UI's own envelope.
local function mail(DUI, ns)
    local theirs = DUI:GetModule("InfoPanel").ns.Minimap.mail
    T.truthy(theirs and theirs.glyph, "fixture: Daylight UI made it")
    local ours = ns.Minimap.Frames().mail
    local function hex(t) return ns.Style.ToHex({ t:GetVertexColor() }) end
    return theirs, ours, ours and { body = hex(ours.fill), ink = hex(ours.ink), shade = hex(ours.shade) }
end

T.test("minimap: new mail is an envelope in its own color over its own shape's shadow, and off gives Daylight UI's back", function()
    local DUI, ns = load()
    switch(ns, true)
    local theirs, ours, c = mail(DUI, ns)
    local hex, C = ns.Style.ToHex, ns.Style.COMIC
    local look = { body = hex(C.gold), ink = "#FFFFFF", shade = hex(ns.Get("minimap.shadowColor")) }
    T.deq(c, look, "gold, its lines in the art's own colors")
    T.truthy(ours:IsShown())
    T.eq(ours:GetParent(), theirs.case, "in Daylight UI's frame, so it fades with it")
    T.falsy(theirs.glyph:IsShown(), "Daylight UI's envelope is not under it")
    for _, t in ipairs({ ours:GetRegions() }) do
        T.eq(t:IsShown(), t == ours.fill or t == ours.light or t == ours.dark or t == ours.ink or t == ours.shade, "nothing drawn but the envelope")
    end

    local db = ns.mod.db.minimap

    -- Its shadow is its own shape, 2 px straight down, so the envelope looks centered.

    local _, _, _, x, y = ours.shade:GetPoint(1)
    local one = ns.Geometry.Px(ours, 1)
    T.near(x, 0, 1e-6)
    T.near(y, -2 * one, 1e-6)
    T.truthy(ours.shade:GetTexture():find("MailShade-30", 1, true))

    db.mailColor, db.mailAlpha, db.shadowAlpha = { 1, 0.5, 0 }, 0.5, 0.4
    ns.Minimap.Apply()
    T.eq(select(3, mail(DUI, ns)).body, hex({ 1, 0.5, 0 }), "the player's color")
    for _, t in ipairs({ ours.fill, ours.light, ours.dark, ours.ink }) do T.near(select(4, t:GetVertexColor()), 0.5, 1e-6) end
    T.near(select(4, ours.shade:GetVertexColor()), 0.2, 1e-6, "the shadow goes with it")
    db.mailColor, db.mailAlpha, db.shadowAlpha, db.mailStyle = nil, nil, nil, "dark"
    ns.Minimap.Apply()
    T.deq(select(3, mail(DUI, ns)), look, "a style saved by an older version changes nothing")

    switch(ns, false)
    T.truthy(theirs.glyph:IsShown(), "off")
    T.falsy(ours:IsShown())
end)

T.test("minimap: the envelope and the tracking button's magnifier trade places with Daylight UI's in a fade", function()
    local DUI, ns = load()
    local M = DUI:GetModule("InfoPanel").ns.Minimap
    local case = CreateFrame("Frame", nil, _G.Minimap)
    local d = { kind = "tracking", btn = CreateFrame("Button", nil, _G.Minimap), case = case, glyph = case:CreateTexture() }
    switch(ns, true)
    M.PaintButton(d)
    local theirs, ours = mail(DUI, ns)
    local search = ns.Minimap.Frames().search
    T.eq(search.face.icon, "search")
    T.truthy(search:IsShown() and not d.glyph:IsShown())
    T.eq(ns.Style.ToHex({ search.face.fill:GetVertexColor() }), ns.Style.ToHex(ns.Get("minimap.buttonColor")), "at rest")
    d.btn.IsMouseOver = function() return true end
    DUI.DB.General().motion = false
    M.PaintButton(d)
    DUI.DB.General().motion = true
    T.eq(ns.Style.ToHex({ search.face.fill:GetVertexColor() }), ns.Style.ToHex(ns.Style.COMIC.gold), "under the pointer")

    stub.timeAnimations = true
    local function trade(on, what)
        local new, old = on and { ours, search } or { theirs.glyph, d.glyph }, on and { theirs.glyph, d.glyph } or { ours, search }
        ns.mod.db.minimap.enabled = on
        ns.Minimap.Apply()
        for i = 1, 2 do
            T.truthy(new[i]:IsShown() and stub.AnimatedAlpha(new[i]) < 0.1, what .. ": the new one starts clear " .. i)
            T.truthy(old[i]:IsShown(), what .. ": the old one is still there " .. i)
        end
        stub.Advance(1)
        stub.RunTimers()
        for i = 1, 2 do T.truthy(new[i]:IsShown() and not old[i]:IsShown(), what .. ": done " .. i) end
    end
    trade(false, "off")
    trade(true, "on")
    stub.timeAnimations = nil
end)

T.test("minimap: the boxes behind the map's small buttons go while it is on, stay away through a layout, and come back off", function()
    local DUI, ns = load()
    local N = DUI:GetModule("InfoPanel").ns
    local M, D, S = N.Minimap, N.Drawer, DUI.Style
    local btn = CreateFrame("Button", nil, _G.Minimap)
    local d = M.DressButton(btn, btn, "tracking")
    T.truthy(d and d.shell and D.glyph and D.strip, "fixture: Daylight UI made them")
    local boxes = { d.shell, S.GetShell(D.glyph), S.GetShell(D.strip) }
    local function shown(want, what) for i, s in ipairs(boxes) do T.eq(s:IsShown(), want, what .. " " .. i) end end
    local function paint(over)
        btn.IsMouseOver = function() return over end
        M.PaintButton(d)
    end
    shown(true, "before")
    switch(ns, true)
    paint(true)
    shown(false, "under the pointer")
    paint(false)
    D.Layout()
    d.shell:Show()
    shown(false, "after Daylight UI drew them again")
    local dots = ns.Minimap.Frames().drawer
    T.eq(dots.face.icon, "addons")
    T.truthy(dots:IsShown() and not D.glyph.dots[1]:IsShown())
    switch(ns, false)
    shown(true, "off")
    T.truthy(D.glyph.dots[1]:IsShown() and not dots:IsShown())
end)

T.test("minimap: the mail envelope is at the same distance from the map's top and left, clear of any border, and drawn 1:1", function()
    local DUI, ns = load()
    local db = ns.mod.db.minimap
    switch(ns, true)
    local function at()
        local f = select(2, mail(DUI, ns))
        local _, to, _, x, y = f:GetPoint(1)
        T.eq(to, _G.Minimap)
        T.near(x, -y, 1e-9)
        local w, h = ns.Geometry.SizePx(f)
        local canvas = w <= 32.5 and 32 or 64
        for _, t in ipairs({ f.fill, f.light, f.dark, f.ink, f.shade }) do
            local _, right, _, bottom = t:GetTexCoord()
            T.near(right * canvas, w, 1e-6, "a texel for each px across")
            T.near(bottom * canvas, h, 1e-6, "and down")
        end
        return ns.Geometry.Snap(x / ns.Geometry.Px(f, 1)), ns.Geometry.Snap(w), ns.Geometry.Snap(h)
    end
    local x, wide, tall = at()
    T.eq(wide, 30)
    T.eq(tall, 24)
    db.mapBorderSize = 10
    ns.Minimap.Apply()
    local band = ns.Construct.Band(10)
    T.eq(at(), band.to + ns.Minimap.MAIL.clear, "pushed in by a wide border")
    db.mapBorderSize = 0
    ns.Minimap.Apply()
    T.eq(at(), x, "with no border it keeps its place")
    for saved, drawn in pairs({ [16] = 16, [27] = 28, [99] = 40, [-3] = 16 }) do
        db.mailSize = saved
        ns.Minimap.Apply()
        T.eq(select(2, at()), drawn, "size " .. saved)
    end
end)

T.test("minimap: mail that arrives pops up once; waiting mail, a login and a loading screen do not", function()
    local DUI, ns = load()
    local waits, plays = true, 0
    _G.HasNewMail = function() return waits end
    switch(ns, true)
    local f = select(2, mail(DUI, ns))
    hooksecurefunc(ns.Moves, "Mail", function(frame)
        T.eq(frame, f)
        plays = plays + 1
    end)
    local function tell(v)
        waits = v
        stub.FireEvent("UPDATE_PENDING_MAIL")
        return plays
    end
    stub.FireEvent("PLAYER_ENTERING_WORLD", true, false)
    T.eq(tell(true), 0, "at login")
    stub.RunTimers()
    T.eq(tell(true), 0, "still waiting")
    tell(false)
    T.eq(tell(true), 1, "new mail")
    T.eq(tell(true), 1, "still waiting")
    tell(false)
    stub.FireEvent("PLAYER_ENTERING_WORLD", false, false)
    T.eq(tell(true), 1, "told after a loading screen")
    stub.RunTimers()
    tell(false)
    switch(ns, false)
    T.eq(tell(true), 1, "off")
    _G.HasNewMail = nil
end)

T.test("minimap: the last mail read ends the envelope, and the next one brings it back", function()
    stub.timeAnimations = true
    local DUI, ns = load()
    DUI:Set("general", "motion", true)
    local waits = true
    _G.HasNewMail = function() return waits end
    switch(ns, true)
    local theirs, f = mail(DUI, ns)
    theirs.case:SetAlpha(1)
    for _, r in ipairs({ f, f.shade, f.fill, f.light, f.dark, f.ink }) do r.__center = { 500, 500 } end
    local function tell(v)
        waits = v
        stub.FireEvent("UPDATE_PENDING_MAIL")
    end
    tell(true)
    tell(false)
    local playing = ns.Ending.Playing()
    T.eq(#playing, 1, "the shared ending plays")
    T.eq(#playing[1].parts, 5, "with its shadow, paper and lines")
    T.falsy(f:IsShown(), "in the envelope's place")
    DUI:GetModule("InfoPanel").ns.Minimap.PaintMail(theirs)
    T.falsy(f:IsShown(), "Daylight UI's paint does not bring it back")
    tell(true)
    T.truthy(f:IsShown(), "new mail does")
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
    _G.HasNewMail = nil
end)
