local stub = require("stub")
local W = require("target_world")
local clip = require("chat_clip")
local drawn = require("drawn")
local Face = require("rail_face")
local mob, load, retarget = W.mob, W.load, W.retarget

-- The Target rail's round-one corrections (docs/tasks/p1-target-rail-two.yaml corrections).
-- Every assertion reads what the frame drew: the rail's frame and housing, the crest texture,
-- the font strings. None retargets before it asserts, unless the test says so.

local REF = 1.2

-- A region's screen rect, or nil when it is not placed.
local function rect(r)
    local l, rr, t, b = clip.Screen(r)
    if not l then return nil end
    return { l = l, r = rr, t = t, b = b }
end

-- One physical px in screen units on f's frame.
local function unit(ns, f) return ns.Geometry.Px(f.frame, 1) * f.frame:GetEffectiveScale() end

local function sameColor(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for i = 1, 3 do if math.abs(a[i] - b[i]) > 1e-4 then return false end end
    return true
end

-- What the rail drew, from the drawn objects: its screen rect, its housing's last paint
-- (cut, width, border color, glow color), its tag's outline (its corners and thickness), and the
-- crest's rect and vertex color.
local function drawnRail(ns, f)
    local rail = f.rail
    if not rail.frame:IsShown() then return nil end
    local h = rail.housing.last or {}
    local o = { rect = Face.rect(ns, f, rail), cut = Face.cut(rail), w = h.w, scale = h.scale,
        border = rail.tag.ink.on and rail.tag.ink.key, borderColor = h.border and h.border.color,
        borderAlpha = h.border and h.border.alpha, glow = h.glow and h.glow.color }
    if rail.crest and rail.crest:IsShown() then
        o.crest = rect(rail.crest)
        o.crestColor = { rail.crest:GetVertexColor() }
    end
    return o
end

local function fmt(o)
    if not o then return "none" end
    local r = o.rect
    return ("[%.3f %.3f %.3f %.3f] cut %s border %s %s glow %s crest %s"):format(r.l, r.r, r.t, r.b, tostring(o.cut),
        tostring(o.border), o.borderColor and table.concat(o.borderColor, ",", 1, 3) or "-",
        o.glow and table.concat(o.glow, ",", 1, 3) or "-", o.crest and ("%.3f %.3f"):format(o.crest.l, o.crest.b) or "-")
end

local function same(a, b, eps)
    if not a or not b then return a == b end
    eps = eps or 1e-6
    local function close(x, y) return type(x) == "number" and type(y) == "number" and math.abs(x - y) <= eps or x == y end
    for _, key in ipairs({ "l", "r", "t", "b" }) do if not close(a.rect[key], b.rect[key]) then return false end end
    if not (close(a.cut, b.cut) and close(a.w, b.w) and close(a.border, b.border)) then return false end
    if not (sameColor(a.borderColor, b.borderColor) and sameColor(a.glow, b.glow)) then return false end
    if (a.crest == nil) ~= (b.crest == nil) then return false end
    return true
end

-- == 2. Every body appearance setting repaints the rail in the same pass ==

local NEW = { 0.2, 0.6, 0.9 }
local BODY = {
    { "border.size", 3 }, { "border.size", 0.5 }, { "border.alpha", 0.4 }, { "border.alpha", 0 },
    { "border.source", "custom" }, { "border.color", NEW, { "border.source", "custom" } },
    { "border.source", "end" }, { "border.sides", "bottom" },
    { "bloom.source", "custom" }, { "bloom.custom", NEW, { "bloom.source", "custom" } }, { "bloom.source", "end" },
    { "health.cut", 20 }, { "health.cut", 0 }, { "w", 300 }, { "w", 211 }, { "h", 40 }, { "h", 17 },
    { "health.mode", "dark" }, { "health.source", "custom" }, { "health.custom", NEW },
}

T.test("target rails corrections: each body appearance setting alone repaints the rail as a fresh draw would", function()
    local unitT = mob({ classification = "rareelite" })
    local _, ns = load({ target = unitT })
    local inst = ns.Player.Target
    inst.Set("rail.border.source", "class")
    retarget(unitT)
    local bad = {}
    for _, c in ipairs(BODY) do
        if c[3] then inst.Set(c[3][1], c[3][2]) end
        T.truthy(inst.Set(c[1], c[2]), c[1] .. " stored")
        local f = inst.Frame()
        local now = drawnRail(ns, f)
        retarget(unitT)
        local fresh = drawnRail(ns, f)
        if not same(now, fresh, 1e-6) then
            bad[#bad + 1] = ("%s = %s: rail %s, a fresh draw %s"):format(c[1], tostring(c[2]), fmt(now), fmt(fresh))
        end

        -- The rail's edge is the body's drawn border and bloom.

        local m = f.material
        if inst.Store()["rail.border.source"] ~= "custom" then
            if not sameColor(now.borderColor, m.border.color) then bad[#bad + 1] = c[1] .. ": the rail's border color" end
            if not sameColor(now.glow, m.bloom.color) then bad[#bad + 1] = c[1] .. ": the rail's glow color" end
        end
        inst.Reset(c[1])
        if c[3] then inst.Reset(c[3][1]) end
    end
    T.eq(table.concat(bad, "\n"), "", "rails that did not follow a body setting")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("target rails corrections: Border thickness leaves the rail's own outline, with no retarget", function()
    local _, ns = load({ target = mob({ classification = "rare" }) })
    local inst = ns.Player.Target
    local f = inst.Frame()
    local ink = f.rail.tag.ink
    local was = ink.key
    local size = inst.Store()["border.size"] + 1.5
    T.truthy(inst.Set("border.size", size))
    T.eq(f.material.border.size, size)
    T.truthy(ink.on, "its outline drawn")
    T.eq(ink.key, was, "its outline")
end)

-- == 3. The rail keeps its width; past the bevel only when the body is narrower (D14 U4) ==

T.test("target rails corrections: the rail keeps its width at every width, ending before the bevel while it fits", function()
    local long = "Overlord Mok'Morokk the Unyielding"
    for _, c in ipairs({ { "normal", long }, { "elite", long }, { "elite", "Dark Iron Sapper" } }) do
        local u0 = mob({ classification = c[1], name = c[2] })
        local _, ns = load({ target = u0 })
        local inst = ns.Player.Target
        retarget(u0)
        local bad, wide = {}, nil
        for w = 368, 40, -1 do
            inst.Set("w", w)
            local f = inst.Frame()
            local k = f.px.k / REF
            local top = f.px.W - math.floor(f.values.mat.cut * k + 0.5)
            local body, u = rect(f.health), unit(ns, f)
            T.truthy(f.rail.frame:IsShown(), c[1] .. ", width " .. w .. ": the name rail drawn")
            local rr = Face.rect(ns, f, f.rail)
            wide = wide or rr.r - rr.l
            if math.abs(rr.r - rr.l - wide) > 1e-3 then
                bad[#bad + 1] = ("%s, width %d: %.3f wide, %.3f at 368"):format(c[1], w, rr.r - rr.l, wide)
            end
            if wide <= top * u - 1e-6 and rr.r > body.l + top * u + 1e-6 then
                bad[#bad + 1] = ("%s, width %d: right edge %.3f past the body's top end %.3f"):format(c[1], w, rr.r,
                    body.l + top * u)
            end
        end
        T.eq(table.concat(bad, "\n"), "", c[1])
    end
end)

-- == 4. The rank's icon depends only on the rank ==

T.test("target rails corrections: a narrow or hidden name never decides whether the rank's icon shows", function()
    local _, ns = load({ target = mob({ classification = "elite" }) })
    local inst = ns.Player.Target
    local f = inst.Frame()
    local function shown() return f.rail.frame:IsShown() and f.rail.crest:IsShown() end
    T.truthy(shown(), "at the default width")
    inst.Set("rail.maxWidth", 30)
    T.truthy(shown(), "rail.maxWidth 30")
    inst.Reset("rail.maxWidth")
    inst.Set("w", 130)
    inst.Set("rail.name.on", false)
    for _, name in ipairs({ "A", "Another Longname" }) do
        stub.units.target.name = name
        stub.FireEvent("UNIT_NAME_UPDATE", "target")
        T.truthy(shown(), "the name off, " .. name)
    end
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == 7. The crest draws at its set size ==

-- Every size the control allows (0 to 60 by 0.5, WorkspacePlayer.lua "Crest size") at UI scales
-- 1, 0.64 and 0.5333. Size 0 is off; any size over 0 draws at least one physical px. Its box
-- widens with it, so it never meets the name; taller than the rail, it runs past it (D14).
for _, scale in ipairs({ 1, 0.64, 0.5333 }) do
    T.test(("target rails corrections: the crest draws at every crest size as set, inside its end of the rail, at UI scale %s")
        :format(scale), function()
        local _, ns = load({ target = mob({ classification = "elite" }),
            before = function() stub.SetScreen(5120, 1440, scale) end })
        local inst = ns.Player.Target
        local f = inst.Frame()
        local bad = {}
        for _, h in ipairs({ 21, 30, 12 }) do
            inst.Set("rail.height", h)
            for size = 0, 60, 0.5 do
                inst.Set("rail.crest.size", size)
                local rr, c = Face.rect(ns, f, f.rail), f.rail.crest

                -- At the default width the crest fits, so it draws at every size over 0.

                local want = size > 0
                local shown = c and drawn.drawn(c) or false
                if shown ~= want then
                    bad[#bad + 1] = ("rail %d, crest %s: crest drawn %s, want %s"):format(h, size, tostring(shown), tostring(want))
                end
                if shown then
                    local cr = rect(c)
                    local u = unit(ns, f)
                    if cr.l < rect(f.rail.name).r - 1e-6 or cr.r > rr.r + 1e-6 then
                        bad[#bad + 1] = ("rail %d, crest %s: crest [%.2f %.2f %.2f %.2f] outside the rail [%.2f %.2f %.2f %.2f]")
                            :format(h, size, cr.l, cr.r, cr.t, cr.b, rr.l, rr.r, rr.t, rr.b)
                    end
                    local px = math.max(1, math.floor(size * f.px.k / REF + 0.5))
                    if math.abs((cr.t - cr.b) / u - px) > 1e-3 or math.abs((cr.r - cr.l) / u - px) > 1e-3 then
                        bad[#bad + 1] = ("rail %d, crest %s: drawn %.2f x %.2f px, want %d"):format(h, size, (cr.r - cr.l) / u,
                            (cr.t - cr.b) / u, px)
                    end
                end
            end
        end
        T.eq(table.concat(bad, "\n"), "")
    end)
end

-- == 8. Legacy values ==

T.test("target rails corrections: a stored rank source shows the body's color in its dropdown; a stored flip is ignored", function()
    local _, ns = load({ target = mob({ classification = "elite" }) })
    local inst = ns.Player.Target
    local st = ns.Layout.Peek("target")
    st["rail.border.source"], st["rail.glow.source"] = "rank", "rank"
    st["rail.glow.alpha"] = 0.5                 -- a glow at 0 has no color row
    ns.Workspace.Open("target")
    local found = {}
    local win = ns.Workspace.Window()
    for tab = 1, #T.sections(win) do
        ns.Workspace.SelectTab(tab)
        win = ns.Workspace.Window()
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                local label = type(c) == "table" and c.label and T.label(c)
                if label == "Rail border color" or label == "Rail glow color" then
                    if c.Refresh then c:Refresh() end
                    found[label] = stub.Text(c.value)
                end
            end
        end
    end
    ns.Workspace.Close()
    T.eq(found["Rail border color"], "The body's color")
    T.eq(found["Rail glow color"], "The body's color")

    inst.Set("showAmount", true)
    local f = inst.Frame()
    local before = rect(f.text.amount)
    st["rail.flip"] = true
    inst.Layout()
    local after = rect(f.text.amount)
    T.eq(f.boxes.amount.align, "RIGHT", "the amount keeps its end")
    T.truthy(math.abs(after.r - before.r) < 1e-6, ("the amount stays at x %.3f, not %.3f"):format(before.r, after.r))
end)

-- == 10. The amount beside the rail ==

-- The rail keeps its own width (D14 U4), so a wide amount may overlap it; neither hides.
T.test("target rails corrections: Show amount on, the amount and the rail draw at every width", function()
    local bad = {}
    for _, c in ipairs({ "normal", "elite", "rareelite", "worldboss" }) do
        local u0 = mob({ classification = c, level = c == "worldboss" and -1 or 58 })
        local _, ns = load({ target = u0 })
        local inst = ns.Player.Target
        retarget(u0)
        local function check(w)
            local f = inst.Frame()
            T.truthy(f.text.amount:IsShown(), "the amount shown")

            if not f.rail.frame:IsShown() then bad[#bad + 1] = ("%s, width %s: no rail"):format(c, w) end
            if c ~= "normal" and not f.rail.crest:IsShown() then bad[#bad + 1] = ("%s, width %s: no icon"):format(c, w) end
        end
        inst.Set("showAmount", true)
        check("default")
        for w = 367, 120, -7 do
            inst.Set("w", w)
            check(w)
        end
    end
    T.eq(table.concat(bad, "\n"), "")
end)

-- == Round two, 8. A change that keeps the rail's geometry never anchors it again ==

T.test("target rails corrections: ten border-opacity changes never anchor the rail again", function()
    local u0 = mob({ classification = "rareelite" })
    local _, ns = load({ target = u0 })
    local inst = ns.Player.Target
    retarget(u0)
    local f = inst.Frame()
    local n = 0
    local real = f.rail.frame.SetPoint
    f.rail.frame.SetPoint = function(...) n = n + 1 return real(...) end
    for i = 1, 10 do inst.Set("border.alpha", 1 - i * 0.05) end
    T.eq(n, 0, "rail anchors on ten border-opacity changes")
    T.truthy(f.rail.frame:IsShown(), "the rail still drawn")
    inst.Set("rail.x", 10)
    T.truthy(n > 0, "an offset anchors it again")
end)
