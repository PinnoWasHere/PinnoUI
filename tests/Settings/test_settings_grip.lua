local stub = require("stub")
local clip = require("chat_clip")

-- A grip drag's step draws again only what the new size changes (Workspace.Layout(true)). What it leaves alone hangs from the window's sides,
-- so at the end of a drag every ground stands where a full layout puts it.

local PIECES = { "fill", "left", "right", "rays", "dots", "corner", "rule" }

-- Every shown piece of the window's grounds: its box in px from the window's top left, and its corners' offsets from the box.
local function pieces(ns, win)
    local out, u = {}, ns.Geometry.Px(win.p.frame, 1)
    local px = u * win.p.frame:GetEffectiveScale()
    local x0, _, y0 = clip.Screen(win.p.frame)
    local function add(name, t)
        if not (t and t:IsShown() and t:GetAlpha() > 0) then return end
        local l, r, top, b = clip.Screen(t)
        local box = { (l - x0) / px, (r - x0) / px, (y0 - top) / px, (y0 - b) / px }
        local offsets = rawget(t, "__vertexOffsets") or {}
        for i = 1, 4 do
            local v = offsets[i] or { 0, 0 }
            box[#box + 1], box[#box + 2] = v[1] / u, v[2] / u
        end
        out[name] = box
    end
    local function panel(name, o)
        for _, k in ipairs(PIECES) do add(name .. " " .. k, o[k]) end
        for i, t in ipairs(o.ink and o.ink.quads or {}) do add(name .. " line " .. i, t) end
    end
    for _, name in ipairs({ "page", "head", "foot", "rail", "splash", "aside", "strip", "tag", "plate", "paper" }) do panel(name, win.sheet[name]) end
    for i, e in ipairs(win.page.child.pinnoEnds or {}) do panel("ending " .. i, { fill = e.panel.fill, ink = e.panel.ink, dots = e.dots }) end
    for i, row in ipairs(win.page.rows) do
        if row.section then panel("card " .. i, { fill = row.section.panel.fill, ink = row.section.panel.ink, rule = row.section.rule }) end
    end
    return out
end

-- Drags the grip dx, dy px a step for n steps, and calls held() before the release.
local function drag(ns, win, dx, dy, n, held)
    local f = win.p.frame
    local unit = ns.Geometry.Px(f, 1) * f:GetEffectiveScale()
    stub.cursorPos = { 500, 500 }
    _G.IsMouseButtonDown = function() return true end
    win.grip:GetScript("OnMouseDown")(win.grip, "LeftButton")
    for i = 1, n do
        stub.cursorPos = { 500 + dx * i * unit, 500 - dy * i * unit }
        win.grip:GetScript("OnUpdate")(win.grip, 1 / 60)
    end
    held()
    _G.IsMouseButtonDown = function() return false end
    win.grip:GetScript("OnMouseUp")(win.grip, "LeftButton")
end

for _, id in ipairs({ "player", "threat", "bags" }) do
    T.test("settings grip: a drag on the " .. id .. " page leaves every ground where the full layout puts it", function()
        local _, ns = stub.LoadPlugin({ module = true })
        ns.Workspace.Open(id)
        local win = ns.Workspace.Window()
        for _, way in ipairs({ { 7, 5, 30 }, { -9, -7, 45 } }) do
            local w0, live = win.p.w, nil
            drag(ns, win, way[1], way[2], way[3], function() live = pieces(ns, win) end)
            T.truthy(win.p.w ~= w0, "the window took the new width")
            local seen, far, where = 0, 0, ""
            for name, full in pairs(pieces(ns, win)) do
                seen = seen + 1
                T.truthy(live[name], name .. " showed while held")
                for i, v in ipairs(live[name] or {}) do
                    if math.abs(v - full[i]) > far then far, where = math.abs(v - full[i]), name .. " " .. i end
                end
            end
            T.truthy(seen > 25, "pieces seen: " .. seen)
            T.truthy(far < 0.1, "none is off by a tenth of a px: " .. far .. " " .. where)
        end
        ns.Workspace.Close()
    end)
end

T.test("settings grip: a frame's px is read once a drag, and again after it", function()
    local _, ns = stub.LoadPlugin({ module = true })
    local f, G, kept = CreateFrame("Frame", nil, UIParent), ns.Geometry, {}
    local one = G.Px(f, 1)
    G.KeepUnits(kept, function() T.near(G.Px(f, 3), 3 * one, 1e-9) end)
    f:SetScale(2)
    G.KeepUnits(kept, function() T.near(G.Px(f, 1), one, 1e-9, "kept through the drag") end)
    G.KeepUnits(kept, function()
        G.KeepUnits({}, function() T.near(G.Px(f, 1), one / 2, 1e-9, "one inside another reads its own") end)
        T.near(G.Px(f, 1), one, 1e-9, "and leaves the outer one kept")
    end)
    T.near(G.Px(f, 1), one / 2, 1e-9, "read anew after it")
    G.KeepUnits(kept, error, "stop")
    T.eq(#stub.errors, 1, "an error in a step is told")
    stub.errors = {}
    f:SetScale(4)
    T.near(G.Px(f, 1), one / 4, 1e-9, "and ends it too")
end)
