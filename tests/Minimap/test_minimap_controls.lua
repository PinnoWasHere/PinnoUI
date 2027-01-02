local stub = require("stub")
require("former_look").Use()

-- The Minimap page's size, scale and place (docs/tasks/p1-minimap.yaml corrections, owner ask
-- 2026-12-16): the held map size, Daylight UI's info panel scale and spot, and PenUltimate UI's border,
-- shadow and strip on the map's drawn rect at every panel and master scale. The fake game lays
-- nothing out: each test sizes our frames and centers the panel as the client's layout would.

local HELD = { "map.size", "map.shape", "data.enabled" }
local MOVER = "infopanel"

local function load(master)
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, before = function()
        require("panelworld").world()
        stub.SetUnits({ player = { name = "Me", class = "SHAMAN", friend = true } })
    end, after = master and function(DUI) DUI.DB.General().scale = master end or nil })
    stub.SetScreen(5120, 1440, 0.64)
    stub.RunTimers()
    return DUI, ns
end

local function switch(ns, on)
    ns.mod.db.minimap.enabled = on
    ns.Minimap.Apply()
    stub.RunTimers()
end

local function near(a, b, what, tol)
    T.truthy(type(a) == "number" and type(b) == "number" and math.abs(a - b) <= (tol or 1e-6),
        (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

-- Hold records Daylight UI keeps for the three held paths.
local function holdRecords()
    local held, n = {}, 0
    for _, path in ipairs(HELD) do held[path] = true end
    for _, list in pairs(_G.DaylightUIDB.pluginHolds or {}) do
        for _, h in pairs(list) do if h.scope == "InfoPanel" and held[h.path] then n = n + 1 end end
    end
    return n
end

local function holders(DUI)
    local n = 0
    for _, path in ipairs(HELD) do if DUI.APIReport.HeldBy("InfoPanel", path) ~= nil then n = n + 1 end end
    return n
end

local function controls(ns)
    local out = {}
    ns.Workspace.Open("minimap")
    local win = ns.Workspace.Window()
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            local label = c and (c.o.label or c.text and c.text:GetText())
            if label then out[type(label) == "function" and label() or label] = c end
        end
    end
    return out
end

-- The map's drawn size in UIParent units: its own size at its effective scale.
local function mapDrawn()
    local mm = _G.Minimap
    local r = mm:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return mm:GetWidth() * r, mm:GetHeight() * r
end

-- The client's layout of our frames: each anchored to the map takes its drawn rect, and a size
-- change runs the frame's OnSizeChanged.
local function lay(ns)
    local F = ns.Minimap.Frames()
    local w, h = mapDrawn()
    local function size(f, fw, fh)
        if math.abs(f:GetWidth() - fw) < 1e-9 and math.abs(f:GetHeight() - fh) < 1e-9 then return end
        f:SetSize(fw, fh)
        local run = f:GetScript("OnSizeChanged")
        if run then run(f, fw, fh) end
    end
    size(F.ring, w, h)
    size(F.shade, w, h)
    size(F.strip, w, F.strip:GetHeight())
    stub.RunTimers()
end

-- The panel's center as the client lays it out: from its first point on UIParent's center (a
-- spot Daylight UI placed) and its size, else (300, 200) from the screen's center.
local SIGN = { CENTER = { 0, 0 }, TOPLEFT = { -1, 1 }, TOP = { 0, 1 }, TOPRIGHT = { 1, 1 }, LEFT = { -1, 0 },
    RIGHT = { 1, 0 }, BOTTOMLEFT = { -1, -1 }, BOTTOM = { 0, -1 }, BOTTOMRIGHT = { 1, -1 } }

local function center(DUI)
    local holder = DUI.API.GetMoverFrame(MOVER)
    holder.GetCenter = function(self)
        local r = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local p, rel, rp, x, y = self:GetPoint(1)
        local cx, cy = 300, 200
        if rel == UIParent and rp == "CENTER" and SIGN[p] then
            local s = SIGN[p]
            cx = x * r - s[1] * self:GetWidth() * r / 2
            cy = y * r - s[2] * self:GetHeight() * r / 2
        end
        return (cx + UIParent:GetWidth() / 2) / r, (cy + UIParent:GetHeight() / 2) / r
    end
end

-- == The scale fix (owner report 2026-12-16 12:06) ==

T.test("minimap controls: the border encloses the map and the strip matches its width at every scale", function()
    for _, master in ipairs({ 1, 1.25 }) do
        local DUI, ns = load(master)
        switch(ns, true)
        lay(ns)

        -- Painted on the laid-out map, as the client's first paint is.

        ns.Minimap.Apply()
        local F = ns.Minimap.Frames()
        local px = ns.Geometry.Px(F.ring, 1)
        near(F.ring.housing.lastW, mapDrawn() / px, "fixture: the border on the map before any scale", 1e-6)
        for _, piece in ipairs({ 1.3, 0.8, 1 }) do
            local t = "master " .. master .. ", panel " .. piece

            -- Daylight UI's own unlock wheel path.

            DUI.Movers.SetPieceScale(MOVER, piece)
            stub.RunTimers()
            near(DUI.API.GetMoverFrame(MOVER):GetScale(), master * piece, t .. ": fixture, the panel scaled", 1e-6)
            lay(ns)
            local w, h = mapDrawn()
            near(F.ring.housing.lastW, w / px, t .. ": the border as wide as the map", 1e-6)
            near(F.ring.housing.lastH, h / px, t .. ": the border as high as the map", 1e-6)
            near(F.shade.housing.lastW, w / px, t .. ": the shadow under the whole map", 1e-6)
            near(F.strip.housing.lastW, w / px, t .. ": the strip as wide as the map", 1e-6)
        end
    end
end)

T.test("minimap controls: the border's right and bottom sides hang on the map's own, though its size ends inside a px", function()
    local _, ns = load()
    switch(ns, true)
    ns.mod.db.minimap.size = 252
    ns.Minimap.Apply()
    lay(ns)
    ns.Minimap.Apply()
    for _, name in ipairs({ "ring", "strip" }) do
        local f = ns.Minimap.Frames()[name]
        local px = ns.Geometry.Px(f, 1)
        local w = f:GetWidth() / px
        T.truthy(math.abs(w - math.floor(w + 0.5)) > 0.1, "fixture: a part of a px")
        local right, bottom = 0, 0
        for _, t in pairs(f.housing.view.jk) do
            local _, _, lp, lx, ly = t:GetPoint(1)
            local _, _, rp, rx, ry = t:GetPoint(2)
            if t:IsShown() and t:GetAlpha() > 0.99 then
                if lp:find("RIGHT") and math.abs(lx + px) < 1e-6 and math.abs(rx) < 1e-6 then right = right + 1 end
                if lp:find("BOTTOM") and math.abs(ly - px) < 1e-6 and math.abs(ry) < 1e-6 then bottom = bottom + 1 end
            end
        end
        T.truthy(right > 0 and bottom > 0, name .. ": the last column and the last row filled")
    end
end)

-- == Map size ==

T.test("minimap controls: Map size re-holds the one hold at the new size, live", function()
    local DUI, ns = load()
    switch(ns, true)
    local c = controls(ns)["Map size"]
    T.truthy(c, "a Map size slider")
    T.eq(c.o.min, 120, "Daylight UI's own row's range")
    T.eq(c.o.max, 2800)
    T.eq(c.o.step, 2)
    local size = ns.DEFAULTS.minimap.size
    T.eq(c.o.get(), size)
    T.truthy(c.o.reset.isDefault())
    T.eq(holdRecords(), 3, "fixture: three records")
    c.o.set(300)
    stub.RunTimers()
    T.eq(DUI.API.GetSetting("InfoPanel", "map.size"), 300, "held at the new size")
    T.eq(_G.Minimap:GetWidth(), 300, "Daylight UI drew it")
    T.eq(DUI.APIReport.HeldBy("InfoPanel", "map.size"), "PenUltimate UI")
    T.eq(holders(DUI), 3, "the same three paths held")
    T.eq(holdRecords(), 3, "one hold: three records, no second")
    T.eq(ns.Minimap.State(), "on")
    T.falsy(c.o.reset.isDefault())
    c.o.reset.run()
    stub.RunTimers()
    T.eq(DUI.API.GetSetting("InfoPanel", "map.size"), size, "reset")
    switch(ns, false)
    T.eq(DUI.API.GetSetting("InfoPanel", "map.size"), 226, "off gives the player's own size back")
    T.eq(holdRecords(), 0)
    ns.Workspace.Close()
end)

T.test("minimap controls: a Map size typed between the drag's steps is saved, held and shown as typed", function()
    local DUI, ns = load()
    switch(ns, true)
    local c = controls(ns)["Map size"]
    for _, size in ipairs({ 325, 251 }) do
        c.field:SetFocus()
        c.field:SetText(tostring(size))
        c.field:GetScript("OnTextChanged")(c.field, true)
        c.field:ClearFocus()
        stub.RunTimers()
        T.eq(ns.mod.db.minimap.size, size, "saved")
        T.eq(DUI.API.GetSetting("InfoPanel", "map.size"), size, "held")
        T.eq(_G.Minimap:GetWidth(), size, "drawn")
        T.eq(c.field:GetText(), tostring(size), "shown")
    end
    ns.Workspace.Close()
end)

T.test("minimap controls: Map size in a fight waits for its end", function()
    local DUI, ns = load()
    switch(ns, true)
    local c = controls(ns)["Map size"]
    T.truthy(c, "a Map size slider")
    stub.EnterCombat()
    c.o.set(320)
    stub.RunTimers()
    T.eq(DUI.API.GetSetting("InfoPanel", "map.size"), ns.DEFAULTS.minimap.size, "nothing in the fight")
    stub.LeaveCombat()
    stub.RunTimers()
    T.eq(DUI.API.GetSetting("InfoPanel", "map.size"), 320, "held at the fight's end")
    T.eq(holdRecords(), 3)
    ns.Workspace.Close()
end)

-- == Scale ==

T.test("minimap controls: Scale % is Daylight UI's own info panel scale, both ways", function()
    local DUI, ns = load(1.25)
    switch(ns, true)
    local c = controls(ns)["Scale %"]
    T.truthy(c, "a Scale % slider")
    near(c.o.get(), 100, "100 by default")
    c.o.set(130)
    stub.RunTimers()
    near(DUI.DB.General().frameScales[MOVER], 1.3, "the value the unlock wheel sets")
    near(DUI.API.GetMoverFrame(MOVER):GetScale(), 1.25 * 1.3, "drawn at master times panel")
    DUI.Movers.SetPieceScale(MOVER, 0.9)
    near(c.o.get(), 90, "the unlock wheel's change reads back")
    c.o.reset.run()
    stub.RunTimers()
    T.isnil(DUI.DB.General().frameScales[MOVER], "reset to 100")
    stub.EnterCombat()
    T.truthy(c.o.disabled(), "rests in a fight")
    T.falsy(ns.Minimap.SetScale(1.5), "refused in a fight")
    stub.LeaveCombat()
    ns.Workspace.Close()
end)

-- == Place ==

T.test("minimap controls: X, Y and Reset position move Daylight UI's info panel mover at every master scale", function()
    for _, master in ipairs({ 1, 1.25 }) do
        local DUI, ns = load(master)
        switch(ns, true)
        center(DUI)
        local c = controls(ns)
        local X, Y, R = c["Panel X"], c["Panel Y"], c["Reset position"]
        T.truthy(X and Y and R, "X, Y and Reset position")
        T.falsy(X.o.disabled(), "live out of combat, unlocked")
        near(X.o.get(), 300, master .. ": X reads the panel's center", 0.5)
        X.o.set(-400)
        local pos = DUI.DB.Positions()[MOVER]
        near(pos[1], -400, master .. ": saved as Daylight UI saves a move", 0.5)
        near(pos[2], 200, master .. ": Y kept", 0.5)
        T.eq(pos.at, DUI.Movers.Corner(MOVER), "kept on the panel's own corner")
        Y.o.set(150)
        near(X.o.get(), -400, master .. ": X reads back", 0.5)
        near(Y.o.get(), 150, master .. ": Y reads back", 0.5)
        local x, y = DUI.Movers.Position(MOVER)
        near(x, X.o.get(), master .. ": the unlock editor's X", 0.5)
        near(y, Y.o.get(), master .. ": the unlock editor's Y", 0.5)
        ns.Minimap.SetScale(1.2)
        R.o.run()
        T.isnil(DUI.DB.Positions()[MOVER], "back on Daylight UI's own spot")
        near(DUI.Movers.PieceScale(MOVER), 1.2, "the scale stays")
        ns.Workspace.Close()
    end
end)

T.test("minimap controls: place rests in a fight and while the panel is locked", function()
    local DUI, ns = load()
    switch(ns, true)
    center(DUI)
    local c = controls(ns)
    T.truthy(c["Panel X"], "a Panel X slider")
    T.truthy(ns.Minimap.SetPosition(100, 100))
    local was = DUI.DB.Positions()[MOVER]
    DUI.DB.General().frameLocks = { [MOVER] = true }
    T.truthy(c["Panel X"].o.disabled(), "X rests while locked")
    T.truthy(c["Reset position"].o.disabled(), "Reset rests while locked")
    T.falsy(ns.Minimap.SetPosition(5, 5), "a move refused")
    T.falsy(ns.Minimap.ResetPosition(), "a reset refused")
    T.eq(DUI.DB.Positions()[MOVER], was, "its spot kept")
    DUI.DB.General().frameLocks = {}
    stub.EnterCombat()
    T.truthy(c["Panel Y"].o.disabled(), "Y rests in a fight")
    T.falsy(ns.Minimap.SetPosition(5, 5), "a move refused in a fight")
    T.eq(DUI.DB.Positions()[MOVER], was)
    stub.LeaveCombat()
    ns.Workspace.Close()
end)

T.test("minimap controls: a panel spot or scale typed then Escape is saved as before, in a fight too", function()
    local DUI, ns = load()
    switch(ns, true)
    center(DUI)
    local function abandon(label, value, during)
        local box = controls(ns)[label].field
        box:SetFocus()
        box:SetText(value)
        box:GetScript("OnTextChanged")(box, true)
        if during then during() end
        box:GetScript("OnEscapePressed")(box)
    end
    abandon("Panel X", "-400", function() T.truthy(DUI.DB.Positions()[MOVER], "moved while typed") end)
    T.isnil(DUI.DB.Positions()[MOVER], "never moved: no spot saved")

    T.truthy(ns.Minimap.SetPosition(120, 90))
    local was = DUI.DB.Positions()[MOVER]
    abandon("Panel Y", "-300")
    local now = DUI.DB.Positions()[MOVER]
    for k, v in pairs(was) do T.eq(now[k], v, "the saved spot's " .. tostring(k)) end

    abandon("Scale %", "150", function() near(DUI.DB.General().frameScales[MOVER], 1.5, "scaled while typed") end)
    T.isnil(DUI.DB.General().frameScales[MOVER], "no scale saved")

    -- The undo itself, as a fight starts: saved at once, drawn after it.
    local undo = ns.Minimap.KeepScale().undo
    T.truthy(ns.Minimap.SetScale(1.5))
    stub.RunTimers()
    stub.EnterCombat()
    T.truthy(undo())
    T.isnil(DUI.DB.General().frameScales[MOVER], "no scale saved")
    stub.LeaveCombat()
    stub.RunTimers()
    near(DUI.API.GetMoverFrame(MOVER):GetScale(), 1, "drawn at its own scale after the fight")
end)
