local stub = require("stub")

-- PenUltimate UI's totem timers in the graphite housing (PenUltimateUI/Buffs/Totems.lua, Study 042-B B Graphite Instrument; Paper tags are
-- test_totems_paper.lua's;
-- docs/tasks/p2-totems.yaml) on Daylight UI's real action bars module, which moves the game's
-- TotemFrame above its player frame and dresses each timer (Totems.lua). The fake TotemFrame is
-- Daylight UI's own (tests/abworld.lua) with the other three slots added in the same shape. The
-- checks: it ships off, the housing follows each slot's element, nothing of the game's or Daylight
-- UI's is set or written, recycled and new timers follow, and off gives Daylight UI's look back.

local ABW = require("abworld")

-- The game's timer buttons in slot order: Daylight UI's world makes slot 1 (fire); these are
-- earth, water and air, in the shape of TotemFrame.xml's buttons as abworld builds them.
local function addSlots()
    local tf = _G.TotemFrame
    for slot = 2, 4 do
        local b = CreateFrame("Button", nil, tf)
        b:SetSize(37, 37)
        b.Icon = CreateFrame("Frame", nil, b)
        b.Icon:SetSize(22, 22)
        b.Icon:SetPoint("CENTER")
        b.Icon.Texture = b.Icon:CreateTexture()
        local cd = CreateFrame("Cooldown", nil, b.Icon)
        function cd:SetSwipeTexture(t) self.__swipe = t end
        function cd:SetTexCoordRange(lo, hi) self.__range = { lo, hi } end
        b.Icon.Cooldown = cd
        b.Border = b:CreateTexture()
        b.Duration = b:CreateFontString()
        b.slot = slot
    end
end

-- opts.alpha: the fake game's single-alpha model (a texture's SetAlpha and its vertex alpha are
-- one value, the later call winning), as the client draws.
local function load(opts)
    opts = opts or {}
    stub.AlphaRule = opts.alpha == true
    local DUI, ns = stub.LoadPlugin({ module = true, actionbars = opts.actionbars ~= false, login = opts.login,
        before = function()
        if opts.actionbars ~= false then
            ABW.world()
            addSlots()
        end
        stub.SetUnits({ player = { name = "Me", class = "SHAMAN" } })
    end })
    stub.SetScreen(2560, 1440, 0.64)
    if opts.login ~= false then ns.mod.db.totems.look = "graphite" end
    stub.RunTimers()
    return DUI, ns
end

local function timers()
    local out = {}
    for _, c in ipairs({ _G.TotemFrame:GetChildren() }) do
        if rawget(c, "Icon") then out[#out + 1] = c end
    end
    table.sort(out, function(a, b) return a.slot < b.slot end)
    return out
end

local function switch(ns, on)
    ns.mod.db.totems.enabled = on
    ns.Totems.Apply()
    stub.RunTimers()
end

local function set(ns, key, v)
    ns.mod.db.totems[key] = v
    ns.Totems.Apply()
    stub.RunTimers()
end

-- The game's update (TotemFrameMixin:OnEvent), after which Daylight UI dresses again.
local function gameUpdate()
    local tf = _G.TotemFrame
    tf:GetScript("OnEvent")(tf, "PLAYER_TOTEM_UPDATE")
    stub.RunTimers()
end

local function houseOf(ns, b)
    local h = ns.Totems.Houses()[b]
    return h and h.frame, h
end

local function noErrors()
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end

local function near(a, b) return math.abs(a - b) < 1e-6 end

local function sameColor(c, want)
    return near(c[1], want[1]) and near(c[2], want[2]) and near(c[3], want[3])
end

-- A gradient's two ends as { r, g, b } lists, from the fake game's record of SetGradient.
local function gradient(t)
    local g = rawget(t, "__gradient")
    if not g then return nil end
    return { g[2].r, g[2].g, g[2].b }, { g[3].r, g[3].g, g[3].b }
end

-- Everything drawn on a timer except PenUltimate UI's housing (h's frames): each region's shown
-- state, alpha, colors and points, each frame's level and parent.
local function snap(f, h)
    local skip = {}
    if h then skip[h.frame], skip[h.back] = true, true end
    local out = {}
    local function points(r)
        local list = {}
        for i = 1, r:GetNumPoints() do
            local p, rel, rp, x, y = r:GetPoint(i)
            list[i] = table.concat({ tostring(p), tostring(rel), tostring(rp), tostring(x), tostring(y) }, " ")
        end
        return table.concat(list, "; ")
    end
    local function region(r, path)
        local e = { r:GetObjectType(), r:IsShown(), r:GetAlpha(), points(r) }
        if r:GetObjectType() == "Texture" then e[#e + 1] = { r:GetVertexColor() } end
        out[path] = e
    end
    local function walk(frame, path)
        out[path .. "/frame"] = { frame:GetFrameLevel(), tostring(frame:GetParent()), frame:IsShown(), points(frame),
            frame:GetWidth(), frame:GetHeight(), frame:GetScale() }
        for i, r in ipairs({ frame:GetRegions() }) do region(r, path .. "/r" .. i) end
        for i, c in ipairs({ frame:GetChildren() }) do
            if not skip[c] then walk(c, path .. "/c" .. i) end
        end
    end
    walk(f, "")
    return out
end

local function same(a, b, path)
    path = path or ""
    if type(a) ~= "table" or type(b) ~= "table" then
        if a ~= b then return false, path .. ": " .. tostring(a) .. " ~= " .. tostring(b) end
        return true
    end
    for k, v in pairs(a) do
        local ok, why = same(v, b[k], path .. "/" .. tostring(k))
        if not ok then return false, why end
    end
    for k in pairs(b) do
        if a[k] == nil then return false, path .. "/" .. tostring(k) .. " is new" end
    end
    return true
end

-- The plain fields of a game table (the fake game's own __ fields left out).
local function fields(t)
    local out = {}
    for k in pairs(t) do
        if not (type(k) == "string" and k:find("^__")) then out[#out + 1] = tostring(k) end
    end
    table.sort(out)
    return table.concat(out, ",")
end

T.test("totems: ships off; off draws nothing and follows nothing", function()
    local _, ns = load()
    T.eq(ns.DEFAULTS.totems.enabled, false)
    T.truthy(ns.Totems.Available(), "Daylight UI's timers are there to follow")
    T.eq(#timers(), 4, "fixture: four timers")
    ns.Totems.Apply()
    stub.RunTimers()
    T.eq(ns.Totems.State(), "off")
    T.isnil(next(ns.Totems.Houses()), "no housing made")
    gameUpdate()
    T.isnil(next(ns.Totems.Houses()), "a game update while off makes none either")
    noErrors()
end)

T.test("totems: on houses each timer in graphite with its element's pigment, in the game's slot order", function()
    local DUI, ns = load()
    switch(ns, true)
    T.eq(ns.Totems.State(), "on")
    local S = ns.Style.TOTEMS
    local want = { "fire", "earth", "water", "air" }
    for i, b in ipairs(timers()) do
        local f, h = houseOf(ns, b)
        T.truthy(f, "slot " .. i .. " housed")
        T.truthy(f:IsVisible(), "slot " .. i .. " shown")
        T.eq(f:GetParent(), b, "the housing hangs on its timer")
        T.eq(f:GetFrameLevel(), b.Icon:GetFrameLevel() + 2, "over Daylight UI's edge")
        T.truthy(f:GetFrameLevel() < b.Duration:GetParent():GetFrameLevel(), "under Daylight UI's time text")
        T.falsy(f:IsMouseEnabled(), "clicks pass to the game's timer")
        local e = S.elements[i]
        T.eq(e.key, want[i])
        local lo, hi = gradient(h.pigment)
        T.truthy(lo and sameColor(lo, e.lo) and sameColor(hi, e.hi), "slot " .. i .. " pigment is " .. e.key)
        T.truthy(h.pigment:IsShown(), "pigment shown")
        T.truthy(sameColor({ h.glow.top:GetVertexColor() }, e.lo), "glow in the element's color")
        T.truthy(sameColor({ h.edge.top:GetVertexColor() }, S.edge), "graphite perimeter")
        local E = DUI.Pixel.Px(b, 2)
        local p, rel, rp, x, y = f:GetPoint(1)
        T.eq(p .. rp, "TOPLEFTTOPLEFT")
        T.eq(rel, b.Icon.Texture, "round the icon")
        T.truthy(near(x, -E) and near(y, E), "the perimeter covers Daylight UI's 2 px edge exactly")
        local _, _, _, bx, by = f:GetPoint(2)
        T.truthy(near(bx, E) and near(by, -E - DUI.Pixel.Px(b, 3)), "the pigment strip under the icon")
    end
    noErrors()
end)

T.test("totems: the housing sets nothing on the game's timers or Daylight UI's dressing", function()
    local _, ns = load()
    local tf = _G.TotemFrame
    local before, keys = {}, {}
    for _, b in ipairs(timers()) do
        before[b] = snap(b)
        keys[b] = { fields(b), fields(b.Icon), fields(b.Icon.Texture) }
    end
    local tfKeys = fields(tf)
    local p1, rel1, rp1, x1, y1 = tf:GetPoint(1)
    local scale, parent = tf:GetScale(), tf:GetParent()

    -- Every call that changes a frame, on the game's frames, counted while PenUltimate UI runs.

    local METHODS = { "SetPoint", "ClearAllPoints", "SetParent", "SetWidth", "SetHeight", "SetSize", "SetScale",
        "SetAttribute", "SetScript", "HookScript", "SetFrameLevel", "SetFrameStrata", "Show", "Hide", "SetShown",
        "SetAlpha", "EnableMouse", "RegisterEvent", "SetID" }
    local calls = {}
    local function watch(obj, name)
        for _, m in ipairs(METHODS) do
            local orig = obj[m]
            if type(orig) == "function" then
                rawset(obj, m, function(self, ...)
                    calls[#calls + 1] = name .. ":" .. m
                    return orig(self, ...)
                end)
            end
        end
    end
    watch(tf, "TotemFrame")
    for _, b in ipairs(timers()) do
        watch(b, "timer" .. b.slot)
        watch(b.Icon, "icon" .. b.slot)
        watch(b.Icon.Texture, "texture" .. b.slot)
        watch(b.Icon.Cooldown, "cooldown" .. b.slot)
        watch(b.Duration, "duration" .. b.slot)
    end
    ns.mod.db.totems.enabled = true
    ns.Totems.Apply()
    T.eq(table.concat(calls, ", "), "", "no call on a game frame")
    for _, obj in ipairs({ tf }) do for _, m in ipairs(METHODS) do rawset(obj, m, nil) end end
    for _, b in ipairs(timers()) do
        for _, obj in ipairs({ b, b.Icon, b.Icon.Texture, b.Icon.Cooldown, b.Duration }) do
            for _, m in ipairs(METHODS) do rawset(obj, m, nil) end
        end
    end
    stub.RunTimers()

    for _, b in ipairs(timers()) do
        local _, h = houseOf(ns, b)
        local ok, why = same(before[b], snap(b, h))
        T.truthy(ok, "timer " .. b.slot .. " as Daylight UI dressed it: " .. tostring(why))
        T.eq(fields(b) .. "|" .. fields(b.Icon) .. "|" .. fields(b.Icon.Texture),
            table.concat(keys[b], "|"), "no field written on the game's timer " .. b.slot)
    end
    T.eq(fields(tf), tfKeys, "no field written on TotemFrame")
    local p2, rel2, rp2, x2, y2 = tf:GetPoint(1)
    T.eq(table.concat({ p2, tostring(rel2), rp2, x2, y2 }, " "), table.concat({ p1, tostring(rel1), rp1, x1, y1 }, " "),
        "TotemFrame where Daylight UI put it")
    T.eq(tf:GetScale(), scale)
    T.eq(tf:GetParent(), parent)
    noErrors()
end)

T.test("totems: a recycled timer takes its new element; a new timer is housed after the game's update", function()
    local _, ns = load()
    switch(ns, true)
    local S = ns.Style.TOTEMS
    local first = timers()[1]

    -- The game reuses the fire button for a water totem (TotemFrameMixin:Update), then updates.

    first.slot = 3
    gameUpdate()
    local _, h = houseOf(ns, first)
    local lo = gradient(h.pigment)
    T.truthy(sameColor(lo, S.elements[3].lo), "the reused button wears water")

    -- A button new to the game's pool, made in its update.

    local tf, made = _G.TotemFrame, nil
    function tf:Update()
        if made then return end
        made = CreateFrame("Button", nil, self)
        made:SetSize(37, 37)
        made.Icon = CreateFrame("Frame", nil, made)
        made.Icon:SetSize(22, 22)
        made.Icon.Texture = made.Icon:CreateTexture()
        made.Duration = made:CreateFontString()
        made.slot = 1
    end
    gameUpdate()
    local f2, h2 = houseOf(ns, made)
    T.truthy(f2 and f2:IsVisible(), "the new timer housed")
    T.truthy(sameColor(gradient(h2.pigment), S.elements[1].lo), "in fire")
    noErrors()
end)

-- Daylight UI's first dress of a timer sets every texture under it to alpha 0 (Totems.lua
-- skinTotem hideArt), PenUltimate UI's housing included when it came first.
T.test("totems: a timer housed before Daylight UI first dresses it keeps its housing drawn", function()
    local _, ns = load({ alpha = true })
    switch(ns, true)
    local tf = _G.TotemFrame
    local b = CreateFrame("Button", nil, tf)
    b:SetSize(37, 37)
    b.Icon = CreateFrame("Frame", nil, b)
    b.Icon:SetSize(22, 22)
    b.Icon.Texture = b.Icon:CreateTexture()
    b.Duration = b:CreateFontString()
    b.slot = 4
    ns.Totems.Apply()
    local _, h = houseOf(ns, b)
    T.truthy(h, "housed by PenUltimate UI's own pass")
    gameUpdate()
    local S = ns.Style.TOTEMS
    local want = { [h.edge.top] = 1, [h.edge.left] = 1, [h.glow.top] = S.glowAlpha, [h.shadow.bottom] = S.shadowAlpha }
    for part, a in pairs(want) do
        local _, _, _, got = part:GetVertexColor()
        T.truthy(near(got, a), "drawn after Daylight UI's first dress at its own opacity: " .. tostring(got))
    end
    T.eq(h.pigment:GetAlpha(), 1, "the strip drawn")
    noErrors()
end)

T.test("totems: an expired or recalled totem takes its housing with it", function()
    local _, ns = load()
    switch(ns, true)
    local b = timers()[2]
    b:Hide()                       -- the game hides a timer whose totem is gone
    T.falsy(houseOf(ns, b):IsVisible(), "hidden with its timer")
    _G.TotemFrame:Hide()           -- Totemic Recall: no totems, no frame
    for _, t in ipairs(timers()) do T.falsy(houseOf(ns, t):IsVisible()) end
    noErrors()
end)

T.test("totems: a secret slot reads as no element, without comparing it", function()
    local _, ns = load()
    local b = timers()[1]
    b.slot = stub.Secret(1)
    switch(ns, true)
    local _, h = houseOf(ns, b)
    local lo = gradient(h.pigment)
    T.truthy(sameColor(lo, ns.Style.TOTEMS.edge), "the strip in the edge color")
    T.falsy(h.glow and h.glow.top:IsShown(), "no glow without an element")
    noErrors()
end)

T.test("totems: each layer's color, opacity and size follow their settings", function()
    local DUI, ns = load()
    switch(ns, true)
    local b = timers()[4]
    local f, h = houseOf(ns, b)
    set(ns, "edgeColor", { 0.5, 0.25, 0.75 })
    set(ns, "edgeAlpha", 0.5)
    local r, g, bl, a = h.edge.left:GetVertexColor()
    T.truthy(sameColor({ r, g, bl }, { 0.5, 0.25, 0.75 }) and near(a, 0.5), "edge color and opacity")
    set(ns, "edgeSize", 4)
    local _, _, _, _, y = f:GetPoint(1)
    T.truthy(near(y, DUI.Pixel.Px(b, 4)), "edge size")
    set(ns, "air", { 0.1, 0.2, 0.3 })
    set(ns, "airEnd", { 0.4, 0.5, 0.6 })
    set(ns, "pigmentAlpha", 0.6)
    local lo, hi = gradient(h.pigment)
    T.truthy(sameColor(lo, { 0.1, 0.2, 0.3 }) and sameColor(hi, { 0.4, 0.5, 0.6 }), "the air pair")
    T.truthy(near(rawget(h.pigment, "__gradient")[2].a, 0.6), "strip opacity")
    set(ns, "glowAlpha", 0)
    T.falsy(h.glow and h.glow.top:IsShown(), "glow at 0 hidden")
    set(ns, "shadowAlpha", 0.4)
    set(ns, "shadowColor", { 0.2, 0.2, 0.2 })
    local sr, sg, sb, sa = h.shadow.bottom:GetVertexColor()
    T.truthy(sameColor({ sr, sg, sb }, { 0.2, 0.2, 0.2 }) and near(sa, 0.4), "shadow color and opacity")
    set(ns, "pigment", false)
    T.falsy(h.pigment:IsShown(), "strip off")
    local _, _, _, _, by = f:GetPoint(2)
    T.truthy(near(by, -DUI.Pixel.Px(b, 4)), "the housing closes under the icon")
    noErrors()
end)

T.test("totems: off gives Daylight UI's look back and stops following its passes", function()
    local _, ns = load()
    local before = {}
    for _, b in ipairs(timers()) do before[b] = snap(b) end
    switch(ns, true)
    switch(ns, false)
    T.eq(ns.Totems.State(), "off")
    gameUpdate()
    for _, b in ipairs(timers()) do
        local f, h = houseOf(ns, b)
        T.falsy(f:IsShown() or h.back:IsShown(), "housing hidden")
        local ok, why = same(before[b], snap(b, h))
        T.truthy(ok, "timer " .. b.slot .. " as Daylight UI dresses it: " .. tostring(why))
    end
    switch(ns, true)
    T.truthy(houseOf(ns, timers()[1]):IsShown(), "on again")
    ns.mod.db.enabled = false
    ns.Totems.Apply()
    T.falsy(houseOf(ns, timers()[1]):IsShown(), "PenUltimate UI off takes it too")
    noErrors()
end)

T.test("totems: in a fight the housing follows the game's updates with no blocked call", function()
    local _, ns = load()
    switch(ns, true)
    stub.EnterCombat()
    local first = timers()[1]
    first.slot = 2
    gameUpdate()
    set(ns, "edgeSize", 3)
    local _, h = houseOf(ns, first)
    T.truthy(sameColor(gradient(h.pigment), ns.Style.TOTEMS.elements[2].lo), "earth in combat")
    stub.LeaveCombat()
    T.eq(stub.lockErrors, 0)
    noErrors()
end)

T.test("totems: without Daylight UI's action bars there is nothing to follow and nothing is drawn", function()
    local _, ns = load({ actionbars = false })
    T.falsy(ns.Totems.Available())
    switch(ns, true)
    T.eq(ns.Totems.State(), "off")
    T.isnil(next(ns.Totems.Houses()))
    noErrors()
end)

-- == Round 1 corrections (docs/tasks/p2-totems.yaml fix1) ==

T.test("totems: the slot reads are scanned and compare no secret", function()
    local scan = require("secret_scan")
    local n = 0
    for _, e in ipairs(scan.SCANS) do if e[1] == "totems" then n = n + 1 end end
    T.truthy(n >= 2, "the scans")
    T.eq(table.concat(scan.run("totems"), "\n"), "")

    -- The scan's teeth: a slot compared with nil before plain() rejects a secret is reported.

    local before = table.concat({ "local function element(btn)", "    local slot = btn.slot",
        "    if slot == nil and btn.GetID then slot = btn:GetID() end", "    if not plain(slot) then return nil end",
        "    return S.elements[slot]", "end" }, "\n")
    local found = scan.raw("totems", "Buffs/Totems.lua", "local function element(btn)", { "slot", "GetID()" }, before)
    T.truthy(#found > 0 and found[1]:find("slot == nil", 1, true), "the comparison is caught: " .. tostring(found[1]))
end)

T.test("totems: a secret slot with an ID to fall back on still reads as no element", function()
    local _, ns = load()
    local b = timers()[2]
    b.slot = stub.Secret(2)
    b:SetID(2)
    switch(ns, true)
    local _, h = houseOf(ns, b)
    T.truthy(sameColor(gradient(h.pigment), ns.Style.TOTEMS.edge), "the secret is not passed over for the ID")
    b.slot = nil
    gameUpdate()
    T.truthy(sameColor(gradient(h.pigment), ns.Style.TOTEMS.elements[2].lo), "no slot field: the plain ID")
    noErrors()
end)

T.test("totems: the shadow draws at its own opacity, after every update", function()
    local _, ns = load({ alpha = true })
    switch(ns, true)
    local _, h = houseOf(ns, timers()[1])
    for _, a in ipairs({ 0.01, 0.4, 0.5, 1 }) do
        set(ns, "shadowAlpha", a)
        gameUpdate()
        for _, k in ipairs({ "bottom", "left", "right" }) do
            local _, _, _, got = h.shadow[k]:GetVertexColor()
            T.truthy(near(got, a), "shadow " .. k .. " at " .. a .. ": " .. tostring(got))
        end
    end
    set(ns, "glowAlpha", 0.3)
    local _, _, _, g = h.glow.left:GetVertexColor()
    T.truthy(near(g, 0.3), "glow at its own opacity")
    noErrors()
end)

T.test("totems: a refused hook leaves PenUltimate UI off and nothing drawn", function()
    local _, ns = load()
    local hook = ns.me.Hook
    ns.me.Hook = function() return false end
    switch(ns, true)
    T.eq(ns.Totems.State(), "off", "stands down")
    for _, b in ipairs(timers()) do
        local f, h = houseOf(ns, b)
        T.falsy(f and (f:IsShown() or h.back:IsShown()), "no housing shown on timer " .. b.slot)
    end
    ns.me.Hook = hook
    ns.Totems.Apply()
    stub.RunTimers()
    T.eq(ns.Totems.State(), "on", "on once the hook is taken")
    noErrors()
end)

T.test("totems: Daylight UI's Color by element off gives a neutral strip and no glow", function()
    local DUI, ns = load()
    switch(ns, true)
    local S = ns.Style.TOTEMS
    DUI:Set("ActionBars", "totemTimersElements", false)
    stub.RunTimers()
    T.eq(ns.Daylight.Setting("ActionBars", "totemTimersElements"), false, "Daylight UI's setting")
    gameUpdate()
    for _, b in ipairs(timers()) do
        local _, h = houseOf(ns, b)
        T.truthy(sameColor(gradient(h.pigment), S.edge), "timer " .. b.slot .. ": the strip in the edge color")
        T.falsy(h.glow and h.glow.top:IsShown(), "timer " .. b.slot .. ": no element glow")
    end
    DUI:Set("ActionBars", "totemTimersElements", true)
    stub.RunTimers()
    gameUpdate()
    for i, b in ipairs(timers()) do
        local _, h = houseOf(ns, b)
        T.truthy(sameColor(gradient(h.pigment), S.elements[i].lo), "timer " .. b.slot .. ": its element again")
        T.truthy(h.glow.top:IsShown(), "and its glow")
    end
    noErrors()
end)

T.test("totems: each element's glow has its own color", function()
    local _, ns = load()
    switch(ns, true)
    local S = ns.Style.TOTEMS
    local _, h = houseOf(ns, timers()[1])
    T.truthy(sameColor({ h.glow.top:GetVertexColor() }, S.elements[1].lo), "the approved default: the element's color")
    set(ns, "fire", { 0.2, 0.4, 0.6 })
    T.truthy(sameColor((gradient(h.pigment)), { 0.2, 0.4, 0.6 }), "the strip takes the new color")
    T.truthy(sameColor({ h.glow.top:GetVertexColor() }, S.elements[1].lo), "the glow keeps its own")
    set(ns, "fireGlow", { 0.9, 0.1, 0.1 })
    T.truthy(sameColor({ h.glow.top:GetVertexColor() }, { 0.9, 0.1, 0.1 }), "the glow's own color")
    T.truthy(sameColor((gradient(h.pigment)), { 0.2, 0.4, 0.6 }), "the strip unchanged")
    for _, e in ipairs(S.elements) do
        T.truthy(sameColor(ns.DEFAULTS.totems[e.key .. "Glow"], e.lo), e.key .. " glow defaults to its element")
    end
    noErrors()
end)

T.test("totems: a layer that draws nothing makes no texture; a clear strip gives up its room", function()
    local DUI, ns = load()
    ns.mod.db.totems.pigment = false
    ns.mod.db.totems.glowAlpha = 0
    ns.mod.db.totems.shadowAlpha = 0
    switch(ns, true)
    local b = timers()[1]
    local f, h = houseOf(ns, b)
    T.isnil(h.pigment, "no strip texture")
    T.isnil(h.glow, "no glow textures")
    T.isnil(h.shadow, "no shadow textures")
    T.truthy(h.edge, "the perimeter draws")
    set(ns, "pigmentAlpha", 0)
    set(ns, "pigment", true)
    T.isnil(h.pigment, "a clear strip makes none either")
    local _, _, _, _, by = f:GetPoint(2)
    T.truthy(near(by, -DUI.Pixel.Px(b, 2)), "the housing closes under the icon")
    set(ns, "pigmentAlpha", 1)
    T.truthy(h.pigment and h.pigment:IsShown(), "made when it draws")
    set(ns, "pigmentAlpha", 0)
    T.falsy(h.pigment:IsShown(), "hidden again")
    noErrors()
end)

-- == Neighbouring timers (B2) ==
--
-- The game lays the timers out as a HorizontalLayoutFrame: each spacing (TotemFrame.xml,
-- -6) after the last. The fixture does the same here, after Daylight UI sized them, and gives
-- each icon texture the icon's rect, as TotemButtonTemplate does.

local function layOut()
    local list = timers()
    local tf = _G.TotemFrame
    for i, b in ipairs(list) do
        b.Icon.Texture:SetAllPoints(b.Icon)
        b:ClearAllPoints()
        if i == 1 then b:SetPoint("TOPLEFT", tf, "TOPLEFT", 0, 0)
        else b:SetPoint("TOPLEFT", list[i - 1], "TOPRIGHT", tf.spacing, 0) end
    end
    return list
end

-- Daylight UI's 2 px edge on screen, and how far sideways a piece of a timer's housing may
-- reach: halfway to the next timer. The perimeter, and the glow and drop above and below it,
-- which span the housing's width, may reach as far as Daylight UI's own edge.

local function nativeEdge(DUI, b) return DUI.Pixel.Px(b, 2) * b:GetEffectiveScale() end

local function housingWide(name) return name:find("^edge%.") or name:find("%.top$") or name:find("%.bottom$") end

local function reachRight(DUI, b, icon, mid, name)
    if housingWide(name) then return math.max(mid, icon.r + nativeEdge(DUI, b)) end
    return mid
end

local function reachLeft(DUI, b, icon, mid, name)
    if housingWide(name) then return math.min(mid, icon.l - nativeEdge(DUI, b)) end
    return mid
end

local function housingParts(h)
    local out = {}
    for _, key in ipairs({ "edge", "glow", "shadow" }) do
        for k, t in pairs(h[key] or {}) do out[#out + 1] = { key .. "." .. k, t } end
    end
    if h.pigment then out[#out + 1] = { "pigment", h.pigment } end
    return out
end

T.test("totems: no piece of a timer's housing reaches its neighbour, at the size and spacing extremes", function()
    local drawn = require("drawn")
    local checked = 0
    for _, scale in ipairs({ 0.64, 0.5333 }) do
        for _, size in ipairs({ 50, 100 }) do
            for _, gap in ipairs({ 0, 2 }) do
                local DUI, ns = load()
                stub.SetScreen(2560, 1440, scale)
                DUI:Set("ActionBars", "totemTimersSize", size)
                DUI:Set("ActionBars", "totemTimersGap", gap)
                stub.RunTimers()
                gameUpdate()
                local list = layOut()
                local tag = ("scale %s, size %d%%, gap %d"):format(scale, size, gap)
                T.truthy(near(_G.TotemFrame:GetScale(), size / 100), tag .. ": Daylight UI's size")
                local T2 = DUI.Pixel.Px(list[1], 2)
                local want = math.floor(22 + 2 * T2 + gap + 6 + 0.5)
                T.eq(list[1]:GetWidth(), want, tag .. ": Daylight UI's timer width for the gap")

                -- Every outward piece at its widest.

                for k, v in pairs({ edgeSize = 6, glowSize = 6, glowAlpha = 1, shadowSpread = 8, shadowDrop = 8,
                    shadowAlpha = 1 }) do ns.mod.db.totems[k] = v end
                switch(ns, true)
                for i = 1, #list - 1 do
                    local a, b = list[i], list[i + 1]
                    local ra, rb = drawn.own(a.Icon.Texture), drawn.own(b.Icon.Texture)
                    T.truthy(ra and rb, tag .. ": the icons have a place")
                    local mid = (ra.r + rb.l) / 2
                    T.truthy(rb.l > ra.r - 1e-6, tag .. ": fixture icons apart")
                    local _, ha = houseOf(ns, a)
                    local _, hb = houseOf(ns, b)
                    for _, part in ipairs(housingParts(ha)) do
                        local r = part[2]:IsShown() and drawn.own(part[2])
                        if r then
                            checked = checked + 1
                            local stop = reachRight(DUI, a, ra, mid, part[1])
                            T.truthy(r.r <= stop + 1e-6, tag .. ": timer " .. i .. " " .. part[1] .. " stops halfway or at"
                                .. " Daylight UI's edge (" .. r.r .. " > " .. stop .. ")")
                            T.truthy(r.r < rb.l - 1e-6, tag .. ": timer " .. i .. " " .. part[1] .. " short of the next icon")
                        end
                    end
                    for _, part in ipairs(housingParts(hb)) do
                        local r = part[2]:IsShown() and drawn.own(part[2])
                        if r then
                            local stop = reachLeft(DUI, b, rb, mid, part[1])
                            T.truthy(r.l >= stop - 1e-6, tag .. ": timer " .. (i + 1) .. " " .. part[1]
                                .. " stops halfway or at Daylight UI's edge (" .. r.l .. " < " .. stop .. ")")
                            T.truthy(r.l > ra.r + 1e-6, tag .. ": timer " .. (i + 1) .. " " .. part[1] .. " short of the last icon")
                        end
                    end

                    -- The drop and glow sit under the neighbour's icon and sweep.

                    for _, key in ipairs({ "glow", "shadow" }) do
                        for k, t in pairs(ha[key] or {}) do
                            T.eq(t:GetParent(), ha.back, tag .. ": " .. key .. "." .. k .. " on the back frame")
                        end
                    end
                    for _, t in pairs(ha.edge) do T.eq(t:GetParent(), ha.frame, tag .. ": the perimeter on the housing") end
                    T.truthy(ha.back:GetFrameLevel() < b.Icon:GetFrameLevel(), tag .. ": drop and glow under the icon")
                    T.truthy(ha.back:GetFrameLevel() < b.Icon.Cooldown:GetFrameLevel(), tag .. ": and under the sweep")
                    T.truthy(ha.frame:GetFrameLevel() < b.Duration:GetParent():GetFrameLevel(), tag .. ": under the time")
                end
                noErrors()
            end
        end
    end
    T.truthy(checked > 0, "pieces measured")
end)

T.test("totems: with room to spare, the defaults draw whole", function()
    local DUI, ns = load()
    DUI:Set("ActionBars", "totemTimersGap", 8)
    stub.RunTimers()
    gameUpdate()
    layOut()
    switch(ns, true)
    local b = timers()[2]
    local f, h = houseOf(ns, b)
    local E = DUI.Pixel.Px(b, 2)
    local _, _, _, x = f:GetPoint(1)
    T.truthy(near(x, -E), "the perimeter covers Daylight UI's edge")
    local _, _, _, gx = h.glow.top:GetPoint(1)
    T.truthy(near(gx, -DUI.Pixel.Px(b, 2)), "the glow its full 2 px")
    local _, _, _, sx = h.shadow.bottom:GetPoint(1)
    T.truthy(near(sx, -DUI.Pixel.Px(b, 1)), "the drop its full spread")
    noErrors()
end)

-- == Round 2 corrections (docs/tasks/p2-totems.yaml fix2) ==

-- Daylight UI's pin, tests/test_bars.lua "a /reload in combat": the game's lockdown is back
-- before PLAYER_LOGIN, and Daylight UI sets its timers up only once the fight ends.
T.test("totems: a reload in combat takes the timers once the fight ends, in each timer's element then", function()
    local DUI, ns = load({ login = false })
    local modules = DUI.DB.Active().modules
    modules.PenUltimateUI = modules.PenUltimateUI or {}
    modules.PenUltimateUI.totems = { enabled = true, look = "graphite" }
    stub.combat = true
    stub.FireEvent("PLAYER_LOGIN")
    stub.FireEvent("PLAYER_ENTERING_WORLD")
    stub.RunTimers()
    T.truthy(ns.IsOn("totems.enabled"), "fixture: saved on")
    T.eq(ns.Totems.State(), "off", "waits for the fight's end")
    local first = timers()[1]
    T.falsy(houseOf(ns, first), "nothing painted in the fight")

    -- The game reuses the fire button for a water totem in the fight.

    first.slot = 3
    gameUpdate()
    T.falsy(houseOf(ns, first), "still nothing painted")
    stub.LeaveCombat()
    stub.RunTimers()
    T.eq(ns.Totems.State(), "on", "taken after the fight")
    local S = ns.Style.TOTEMS
    local _, h = houseOf(ns, first)
    T.truthy(h and sameColor(gradient(h.pigment), S.elements[3].lo), "the reused button wears water")
    T.truthy(sameColor({ h.glow.top:GetVertexColor() }, S.elements[3].lo), "and its glow")

    -- Once on, a later fight repaints at each update.

    stub.EnterCombat()
    first.slot = 2
    gameUpdate()
    T.truthy(sameColor(gradient(h.pigment), S.elements[2].lo), "earth in the next fight")
    stub.LeaveCombat()
    T.eq(stub.lockErrors, 0)
    noErrors()
end)

T.test("totems: switched on in a fight, the housing waits for its end and checks the switch again", function()
    local _, ns = load()
    stub.EnterCombat()
    switch(ns, true)
    T.eq(ns.Totems.State(), "off", "waits")
    ns.mod.db.totems.enabled = false
    stub.LeaveCombat()
    stub.RunTimers()
    T.eq(ns.Totems.State(), "off", "switched off again before the end: stays off")
    T.isnil(next(ns.Totems.Houses()), "nothing made")
    stub.EnterCombat()
    switch(ns, true)
    stub.LeaveCombat()
    stub.RunTimers()
    T.eq(ns.Totems.State(), "on", "on after the fight")
    T.truthy(houseOf(ns, timers()[1]):IsShown())
    noErrors()
end)

local drawn = require("drawn")

-- The sideways extent of a timer's housing against its neighbours, on screen.
local function sideways(DUI, ns, list)
    local out = {}
    for i, b in ipairs(list) do
        local _, h = houseOf(ns, b)
        local icon = drawn.own(b.Icon.Texture)
        local e = { icon = icon, T = nativeEdge(DUI, b), parts = {} }
        for _, part in ipairs(housingParts(h)) do
            local r = part[2]:IsShown() and drawn.own(part[2])
            if r then e.parts[#e.parts + 1] = { part[1], r } end
        end
        e.left = h.edge.left:IsShown() and drawn.own(h.edge.left)
        e.right = h.edge.right:IsShown() and drawn.own(h.edge.right)
        out[i] = e
    end
    return out
end

-- Every piece of timer i stops where it may (reachRight / reachLeft) and short of the next icon.
local function bounded(DUI, list, sides, tag)
    for i = 1, #list - 1 do
        local a, b = sides[i], sides[i + 1]
        local mid = (a.icon.r + b.icon.l) / 2
        for _, part in ipairs(a.parts) do
            local stop = reachRight(DUI, list[i], a.icon, mid, part[1])
            T.truthy(part[2].r <= stop + 1e-6 and part[2].r < b.icon.l - 1e-6,
                tag .. ": timer " .. i .. " " .. part[1] .. " at " .. part[2].r .. ", may reach " .. stop)
        end
        for _, part in ipairs(b.parts) do
            local stop = reachLeft(DUI, list[i + 1], b.icon, mid, part[1])
            T.truthy(part[2].l >= stop - 1e-6 and part[2].l > a.icon.r + 1e-6,
                tag .. ": timer " .. (i + 1) .. " " .. part[1] .. " at " .. part[2].l .. ", may reach " .. stop)
        end
    end
end

-- Daylight UI's pin, Totems.lua fitTimer: an icon width the game has not laid out yet reads as
-- 22. The pass that met it must hold once the icon settles, with no further update.
T.test("totems: an icon width not yet laid out bounds the housing as the settled 22 does", function()
    for _, scale in ipairs({ 0.64, 0.5333 }) do
        for _, size in ipairs({ 50, 100 }) do
            for _, bad in ipairs({ "zero", "negative", "secret" }) do
                local DUI, ns = load()
                stub.SetScreen(2560, 1440, scale)
                DUI:Set("ActionBars", "totemTimersSize", size)
                DUI:Set("ActionBars", "totemTimersGap", 0)
                stub.RunTimers()
                gameUpdate()
                local list = layOut()
                for k, v in pairs({ edgeSize = 6, glowSize = 6, glowAlpha = 1, shadowSpread = 8, shadowDrop = 8,
                    shadowAlpha = 1 }) do ns.mod.db.totems[k] = v end
                switch(ns, true)
                local tag = ("scale %s, size %d%%, icon width %s"):format(scale, size, bad)
                local settled = sideways(DUI, ns, list)

                -- PenUltimate UI's pass while every icon reads unsettled, then the icons settle.

                local width = { zero = 0, negative = -22, secret = stub.Secret(22) }
                for _, b in ipairs(list) do
                    rawset(b.Icon, "GetWidth", function() return width[bad] end)
                end
                ns.Totems.Apply()
                for _, b in ipairs(list) do rawset(b.Icon, "GetWidth", nil) end
                local after = sideways(DUI, ns, list)
                bounded(DUI, list, after, tag)
                for i, e in ipairs(after) do
                    T.truthy(near(e.right.r, settled[i].right.r) and near(e.left.l, settled[i].left.l),
                        tag .. ": timer " .. i .. " as the settled pass draws it")
                end
                noErrors()
            end
        end
    end
end)

-- Daylight UI rounds each timer's width to whole units (Totems.lua TimerWidth), so at no spacing
-- the room to halfway can be under its 2 px edge. The perimeter still covers that edge.
T.test("totems: at no spacing the perimeter covers Daylight UI's edge at every size, short of the next icon", function()
    local n, narrow = 0, 0
    for _, scale in ipairs({ 0.64, 0.5333, 0.8 }) do
        local DUI, ns = load()
        stub.SetScreen(2560, 1440, scale)
        DUI:Set("ActionBars", "totemTimersGap", 0)
        stub.RunTimers()
        switch(ns, true)
        for size = 50, 200, 5 do
            for _, edge in ipairs({ 2, 6 }) do
                DUI:Set("ActionBars", "totemTimersSize", size)
                ns.mod.db.totems.edgeSize = edge
                stub.RunTimers()
                gameUpdate()
                local list = layOut()
                ns.Totems.Apply()
                local tag = ("scale %s, size %d%%, edge %d px"):format(scale, size, edge)
                local sides = sideways(DUI, ns, list)
                bounded(DUI, list, sides, tag)
                for i, e in ipairs(sides) do
                    n = n + 1
                    T.truthy(e.left and e.left.l <= e.icon.l - e.T + 1e-6,
                        tag .. ": timer " .. i .. " left covers Daylight UI's edge")
                    T.truthy(e.right and e.right.r >= e.icon.r + e.T - 1e-6,
                        tag .. ": timer " .. i .. " right covers Daylight UI's edge")
                    if i < #sides and (sides[i + 1].icon.l - e.icon.r) / 2 < e.T - 1e-6 then narrow = narrow + 1 end
                end
            end
        end
        noErrors()
    end
    T.truthy(narrow > 0, "fixture: some sizes leave less than the edge to halfway (" .. narrow .. " of " .. n .. ")")
end)

