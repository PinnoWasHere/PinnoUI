local stub = require("stub")
local W = require("tooltip_world")
local clip = require("chat_clip")
local A = require("angled")

-- The thin tooltip border (D13's last bullet; docs/tasks/p3-tooltips.yaml) compared region by
-- region with the switch off, on Simple, Very simple, the Rich card and the fight pill at Daylight
-- UI border thicknesses of 1, 3 and 8 px. Every one of Daylight UI's regions keeps its place, art,
-- layer, mask and color (corners, shadow, cut, glow), its border pieces clear. A coverage
-- model of what draws, sampled over each corner and across each edge, finds the ring W thick
-- along Daylight UI's outer curve and cut, and the background (Daylight UI's own, or PinnoUI's
-- skirt beside it) once everywhere inside the ring, with nothing outside the shape.

local Unit = 2

local function noErrors()
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end

local function on(ns, size)
    ns.mod.db.windows.enabled = true
    ns.mod.db.tooltips.borderSize = size or 2
    ns.mod.db.tooltips.enabled = true
    ns.Windows.Apply()
    ns.Tooltips.Apply()
    stub.RunTimers()
end

local function off(ns)
    ns.mod.db.tooltips.enabled = false
    ns.Tooltips.Apply()
    stub.RunTimers()
end

local function hover(lines)
    stub.units.mouseover = stub.units.mouseover or { name = "Jaina", class = "MAGE", isPlayer = true }
    local tip = W.fill(Unit, lines or { "Jaina", "Level 60 Mage" }, function(t) t.__unit = "mouseover" end)
    W.update(tip)
    stub.RunTimers()
    return tip
end

-- Daylight UI's tooltip border T px: the Tooltip section's own look, so Simple, Very simple, the
-- card and the pill all take it (Tooltip.lua 113-123).
local function thickness(DUI, px)
    DUI:Set("Tooltip", "frameStyle.global", false)
    DUI:Set("Tooltip", "frameStyle.borderPx", px)
    stub.RunTimers()
end

-- Frame f set where the solver can find it, w by h: the fake game lays no tooltip out.
local function at(f, w, h)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 300, -300)
    function f:GetWidth() return w end
    function f:GetHeight() return h end
end

local function sameLook(a, b, what)
    for k, v in pairs(a) do T.eq(b[k], v, what .. ": " .. k) end
    for k in pairs(b) do T.truthy(a[k] ~= nil, what .. ": " .. k .. " is new") end
end

-- == The coverage model ==

local ROOT2 = math.sqrt(2)
local OPPOSITE = { TOPLEFT = "BOTTOMRIGHT", TOPRIGHT = "BOTTOMLEFT", BOTTOMLEFT = "TOPRIGHT", BOTTOMRIGHT = "TOPLEFT" }
local HOLE_KEY = { tl = "TOPLEFT", tr = "TOPRIGHT", bl = "BOTTOMLEFT", br = "BOTTOMRIGHT" }

local function cornerOf(l, r, t, b, key)
    local x = key:find("LEFT") and l or r
    local y = key:find("TOP") and t or b
    return x, y
end

-- Whether mask m keeps screen point (x, y).
local function keeps(m, x, y)
    local file = tostring(m:GetTexture())
    local l, r, t, b = clip.Screen(m)
    if not l then return true end
    local inside = x >= l and x < r and y > b and y <= t
    local hole = file:match("mask%-hole%-(%a%a)%.png")
    if hole then
        if not inside then return true end
        local cx, cy = cornerOf(l, r, t, b, OPPOSITE[HOLE_KEY[hole]])
        local rad = r - l
        return (x - cx) ^ 2 + (y - cy) ^ 2 >= rad * rad
    end
    if file:find("mask-cut-br", 1, true) then
        local size = r - l
        return (r - x) + (y - b) >= size
    end
    return true
end

local function texCoords(t)
    local c = { t:GetTexCoord() }
    if #c == 8 then return c[1], c[5], c[2], c[4] end
    return c[1], c[2], c[3], c[4]
end

-- Whether region t draws screen point (x, y).
local function covers(t, x, y)
    if rawget(t, "__vertexOffsets") then
        local at, rel, es = A.Read(t), select(2, t:GetPoint(1)), t:GetEffectiveScale()
        local _, r, _, foot = clip.Screen(rel)
        local px, py = (x - r) / es, (y - foot) / es

        -- The low end is cut level, the high one upright.

        return py >= at.low[2] and px <= at.high[1] and px >= at.left(py) and px <= at.right(py)
    end
    local l, r, tp, b = clip.Screen(t)
    if not (l and x >= l and x < r and y > b and y <= tp) then return false end
    local file = tostring(t:GetTexture())
    if file:find("corner.png", 1, true) then
        local ul, ur, vt, vb = texCoords(t)
        local fx, fy = (x - l) / (r - l), (tp - y) / (tp - b)
        local u = math.max(0, math.min(1, ul + fx * (ur - ul)))
        local v = math.max(0, math.min(1, vt + fy * (vb - vt)))
        if (1 - u) ^ 2 + (1 - v) ^ 2 > 1 then return false end
    end
    for i = 1, t:GetNumMaskTextures() do
        if not keeps(t:GetMaskTexture(i), x, y) then return false end
    end
    return true
end

local function draws(t)
    if not t:IsVisible() then return false end
    local a = t:GetAlpha() * (select(4, t:GetVertexColor()) or 1)
    local c = rawget(t, "__color")
    if c then a = a * (c[4] or 1) end
    return a > 0
end

-- The shape's depth at local point (x right, y down from the ring's top left, screen units):
-- below 0 outside, from the outer curve, the cut and the edges. A tab's bottom T is open: nil there.
local function depth(x, y, w, h, R, Ts, cut, tab)
    local yb = h - y
    if tab and yb < Ts then return nil end
    local dx = math.min(x, w - x)
    local dy = tab and y or math.min(y, h - y)
    local d
    if dx < R and dy < R and not (tab and y > h / 2) then
        d = R - math.sqrt((R - dx) ^ 2 + (R - dy) ^ 2)
    else
        d = math.min(dx, dy)
    end
    if cut > 0 then d = math.min(d, ((w - x) + yb - cut) / ROOT2) end
    return d
end

-- Samples shell s's corners and edges against the model. A list of what went wrong (empty: none).
local function model(s, tab)
    local o = W.own(s)
    local es = s:GetEffectiveScale()
    local Ts, R, Ws, cut = o.T * es, o.R * es, o.W * es, o.cutAt * es
    local l, r, t, b = clip.Screen(o.at)

    -- The ring's rows past the shell's left and top, and past its right and bottom, where its shape starts.

    local sl, _, st, sb = clip.Screen(s)
    local first, last = sl - l, sb - b
    T.near(t - st, first, 1e-6, "as far over the top as past the left")
    if cut > 0 then cut = cut + 2 * last end
    local open = Ts + last
    local w, h = r - l, t - b
    local ring, skirt = W.ownPieces(s)
    local outline, band = W.pieces(s)
    local rings, skirts, natives = {}, {}, {}
    for _, x in pairs(ring) do if draws(x) then rings[#rings + 1] = x end end
    for _, x in pairs(skirt) do if draws(x) then skirts[#skirts + 1] = x end end
    for _, set in ipairs({ outline, band }) do
        for _, x in pairs(set) do if draws(x) then natives[#natives + 1] = x end end
    end
    local bg = s.bg
    local errs = {}
    if #natives > 0 then errs[#errs + 1] = #natives .. " of Daylight UI's border pieces draw" end
    -- Daylight UI's background corner reaches past the ring's inner curve when the curve is
    -- tight against a thick border (Very simple): the ring lies over it there. A ring thicker than
    -- Daylight UI's border lies over its background all round.
    local wedge = (R - Ts) * ROOT2 > R - Ws
    local over = Ws > Ts + 1e-9
    local eps = 0.03 * es + 1e-6
    local Z = math.max(R, Ts, cut + Ts) + 2 * es
    local step = math.min(Ws, Ts) / 4
    local function count(list, x, y)
        local n = 0
        for i = 1, #list do if covers(list[i], x, y) then n = n + 1 end end
        return n
    end
    local function check(x, y)
        local d = depth(x, y, w, h, R, open, cut, tab)
        local sx, sy = l + x, t - y
        local nr, ns, nb = count(rings, sx, sy), count(skirts, sx, sy), (draws(bg) and covers(bg, sx, sy)) and 1 or 0
        local where = ("(%.2f, %.2f) depth %s"):format(x, y, d and ("%.2f"):format(d) or "open")
        if d == nil or d < -eps then
            if nr + ns > 0 or (d == nil and nb > 0) then
                errs[#errs + 1] = where .. ": outside, drawn " .. nr .. " ring " .. ns .. " skirt " .. nb .. " back"
            end
        elseif d > eps and d < Ws - eps then
            local nearCut = cut > 0 and math.min(w - x, h - y) < Ws * 1.6
            local dx, dy = math.min(x, w - x), math.min(y, h - y)
            local bgOk = over or (wedge and dx < R and dy < R)
            if not (nr == 1 or (nearCut and nr == 2)) or ns > 0 or (nb > 0 and not bgOk) then
                errs[#errs + 1] = where .. ": ring band, drawn " .. nr .. " ring " .. ns .. " skirt " .. nb .. " back"
            end
        elseif d > Ws + eps then
            if nr > 0 or ns + nb ~= 1 then
                errs[#errs + 1] = where .. ": inside, drawn " .. nr .. " ring " .. ns .. " skirt " .. nb .. " back"
            end
        end
    end
    local off0 = step * 0.37
    for _, cx in ipairs({ 0, w - Z }) do
        for _, cy in ipairs({ 0, h - Z }) do
            for i = 0, Z / step do
                for j = 0, Z / step do check(cx + off0 + i * step, cy + off0 + j * step) end
            end
        end
    end
    for i = 0, Z / step do
        local v = off0 + i * step
        check(w / 2 + off0, v)
        check(w / 2 + off0, h - v)
        check(v, h / 2 + off0)
        check(w - v, h / 2 + off0)
    end
    return errs
end

local function modelled(s, what, tab)
    local errs = model(s, tab)
    T.eq(#errs, 0, what .. ": " .. #errs .. " sample(s) wrong, first " .. tostring(errs[1]))
end

-- == Every shell kind at each thickness ==

local KINDS = {
    simple = function(DUI, ns, TT)
        local tip = hover()
        return TT.Tooltip.Shell(tip), tip
    end,
    verysimple = function(DUI, ns, TT)
        local tip = hover()
        return TT.Tooltip.Shell(tip), tip
    end,
    rich = function(DUI, ns, TT)
        local tip = hover()
        local p = TT.RichPanel.Get(tip)
        return p.shell, p
    end,
    pill = function(DUI, ns, TT)
        DUI:Set("Tooltip", "pill", "combat")
        stub.RunTimers()
        stub.units.mouseover = { name = "Ridgeback Boar", isPlayer = false, reaction = 2, health = 31, maxHealth = 100,
            level = 23 }
        stub.EnterCombat()
        hover({ "Ridgeback Boar", "Level 23 Beast" })
        local f = _G.DaylightUITooltipPill
        return f.shell, f
    end,
}

for _, kind in ipairs({ "simple", "verysimple", "rich", "pill" }) do
    for _, px in ipairs({ 1, 3, 8 }) do
        T.test(("tooltips thin: %s at %d px, only the border's thickness changes and the background meets it")
            :format(kind, px), function()
            local DUI, ns, TT = W.load(kind == "pill" and "rich" or kind)
            thickness(DUI, px)
            local s, frame = KINDS[kind](DUI, ns, TT)
            T.truthy(s and s:IsVisible(), "fixture: the shell shows")
            at(frame, 180, kind == "pill" and 22 or 90)
            T.near(s.geo.T / DUI.Style.BorderPx(s:GetParent()) * px, s.geo.T, 1e-9, "fixture: Daylight UI's border " .. px .. " px")
            local native = W.look(frame)
            on(ns)
            T.truthy(ns.Tooltips.On(s), "dressed")
            sameLook(native, W.look(frame), "every one of Daylight UI's regions")
            local o = W.own(s)
            local one = ns.Geometry.Px(s, 1)
            T.near(o.W, 2 * one, 1e-9, "the ring 2 px")
            modelled(s, kind .. " " .. px .. " px")
            -- One px, and none.
            ns.mod.db.tooltips.borderSize = 1
            ns.Tooltips.Apply()
            T.near(o.W, one, 1e-9, "the ring 1 px")
            modelled(s, kind .. " " .. px .. " px, ring 1 px")
            sameLook(native, W.look(frame), "every one of Daylight UI's regions at 1 px")
            -- Given back: Daylight UI's own, exactly.
            off(ns)
            sameLook(native, W.look(frame), "given back")
            T.eq(W.edge(s).ring, 0, "PinnoUI's ring gone")
            if kind == "pill" then stub.LeaveCombat() end
            noErrors()
        end)
    end
end

T.test("tooltips thin: a compare tab is open along its tooltip's top; the tooltip's ring runs under it", function()
    local DUI, ns, TT = W.load("simple")
    local shop = ShoppingTooltip1
    local tab, box = TT.Tooltip.HeaderShell(shop), TT.Tooltip.Shell(shop)
    T.truthy(tab and box, "fixture: the Equipped tab and its tooltip")
    at(shop, 180, 90)
    local h = shop.CompareHeader
    h:ClearAllPoints()
    h:SetPoint("BOTTOMLEFT", shop, "TOPLEFT", 0, 0)
    function h:GetWidth() return 70 end
    function h:GetHeight() return 18 end
    shop:Show()
    h:Show()
    local native = W.look(shop)
    on(ns)
    sameLook(native, W.look(shop), "the tab's 3 px underlap and every other piece")
    local o = W.own(tab)
    T.truthy(o.tab, "laid as a tab")
    T.falsy(o.ring.BOTTOM:IsShown(), "no bottom ring")
    T.falsy(o.skirt.BOTTOM:IsShown(), "no bottom skirt")
    T.falsy(o.rim.BOTTOMLEFT:IsShown() or o.rim.BOTTOMRIGHT:IsShown(), "no bottom corners")
    T.near(select(5, o.ring.LEFT:GetPoint(2)) - ns.Geometry.Px(tab, 1), o.T, 1e-9, "its sides stop at the tooltip's top, from a ring 1 px past its own bottom")
    T.truthy(W.own(box).ring.TOP:IsShown(), "the tooltip's top ring")
    modelled(tab, "the tab", true)
    modelled(box, "its tooltip")
    noErrors()
end)

T.test("tooltips thin: Neon's halos keep their place and strength in the ring's color, and its core line is clear", function()
    local DUI, ns, TT = W.load("simple")
    DUI:Set("general", "glow", "neon")
    DUI:Set("general", "glowCore", 1)
    stub.RunTimers()
    local tip = hover()
    local s = TT.Tooltip.Shell(tip)
    T.truthy(s.glow and s.glow.core, "fixture: Neon's core line")
    at(tip, 180, 90)
    local function lights()
        local out = {}
        for name, set in pairs({ wide = s.glow.wide, tight = s.glow.tight, core = s.glow.core }) do
            for key, t in pairs(set) do
                local c = { t:GetVertexColor() }
                local at = {}
                for i = 1, t:GetNumPoints() do at[i] = table.concat({ select(1, t:GetPoint(i)), select(4, t:GetPoint(i)), select(5, t:GetPoint(i)) }, ",") end
                out[name .. key] = { look = tostring(t:IsShown()) .. table.concat(at, ";") .. tostring(t:GetTexture()), c = c, core = name == "core" }
            end
        end
        return out
    end
    local native = lights()
    on(ns)
    local border = ns.Tooltips.Border().color
    for key, l in pairs(lights()) do
        T.eq(l.look, native[key].look, key .. ": shown, place, art")
        T.near(l.c[4], l.core and 0 or native[key].c[4], 1e-6, key .. ": opacity")
        for i = 1, l.core and 0 or 3 do T.near(l.c[i], border[i], 1e-6, key .. ": the ring's color") end
    end
    modelled(s, "Simple under Neon")
    noErrors()
end)

T.test("tooltips thin: a card's cut changed with no paint after it moves the ring's cut", function()
    local DUI, ns, TT = W.load()
    on(ns)
    local tip = hover()
    local p = TT.RichPanel.Get(tip)
    local s = p.shell
    at(p, 180, 90)
    local was = DUI.Style.GetCut(p)
    T.truthy(was > 0, "fixture: cut")
    DUI.Style.CutShell(p, 0)
    T.eq(W.own(s).cutAt, 0, "followed")
    T.falsy(W.own(s).line:IsShown(), "no cut line")
    modelled(s, "no cut")
    DUI.Style.CutShell(p, was + 4)
    T.eq(W.own(s).cutAt, was + 4)
    modelled(s, "a larger cut")
    noErrors()
end)

T.test("tooltips thin: by default a square shell's border is the chat's, pixel for pixel, at any scale and quarter size", function()
    local B = require("border_rows")
    local DUI, ns, TT = W.load("verysimple")
    DUI:Set("Tooltip", "frameStyle.global", false)
    DUI:Set("Tooltip", "frameStyle.cornerPx", 0)
    stub.RunTimers()
    local s, frame = KINDS.verysimple(DUI, ns, TT)
    on(ns, ns.DEFAULTS.tooltips.borderSize)
    local function look(size, what)
        local one = ns.Geometry.Px(s, 1)
        at(frame, 90 * one, 40 * one)
        ns.mod.db.tooltips.borderSize = size
        ns.Tooltips.Apply()
        T.eq(s.geo.R, 0, "fixture: square")
        local ring = W.ownPieces(s)
        B.same(ns, B.pixels(ns, ring, s), 90, 40, size, what .. ", " .. size .. " px")
    end
    look(ns.Style.WINDOW_RAIL.border.size, "the default")
    for quarter = 4, 16 do look(quarter / 4, "Very simple") end
    frame:SetScale(0.6)
    look(1.25, "at another scale")
    noErrors()
end)
