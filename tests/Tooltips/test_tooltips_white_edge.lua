local stub = require("stub")
local W = require("tooltip_world")
local clip = require("chat_clip")
require("former_look").Use()

-- Nothing of Daylight UI's shows in a dressed tooltip's border (docs/tasks/tooltip-white-edge.yaml), at the owner's
-- settings: a heavy 4 px border sweeping along an accent of five colors, PenUltimate UI's ring 2 px. Sampled along each edge
-- of every tooltip shell: the ring is the topmost piece over its own width, and between it and Daylight UI's background
-- only a background and the card's banner draw.

local FIVE = { count = 5, c1 = { 0.216, 0.129, 0.204 }, c2 = { 0.278, 0.267, 0.463 }, c3 = { 0.282, 0.533, 0.718 },
    c4 = { 0.427, 0.737, 0.725 }, c5 = { 0.549, 0.937, 0.722 } }

local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }

local function owner(style, own)
    local DUI, ns, TT = W.load(style)
    DUI:Set("general", "accentGradient", FIVE)
    DUI:Set("general", "accent", "customGradient")
    DUI:Set("general", "gradientBorder", true)
    DUI:Set("general", "heavyBorder", true)
    DUI:Set("general", "borderPx", 4)
    DUI:Set("general", "cornerPx", 3)
    if own then DUI:Set("Tooltip", "frameStyle.global", false) end
    stub.RunTimers()
    ns.mod.db.tooltips.borderSize = 2
    return DUI, ns, TT
end

local function switch(ns, on)
    ns.mod.db.windows.enabled = true
    ns.mod.db.tooltips.enabled = on
    ns.Windows.Apply()
    ns.Tooltips.Apply()
    stub.RunTimers()
end

local function at(f, w, h)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 300, -300)
    function f:GetWidth() return w end
    function f:GetHeight() return h end
end

local function draws(t)
    if not t:IsVisible() then return false end
    local a = t:GetAlpha() * (select(4, t:GetVertexColor()) or 1)
    local c = rawget(t, "__color")
    return a * (c and c[4] or 1) > 0
end

local function order(t)
    local layer, sub = t:GetDrawLayer()
    return t:GetParent():GetFrameLevel() * 1000 + LAYER[layer] * 100 + (sub or 0)
end

local function textures(f, out)
    for _, r in ipairs({ f:GetRegions() }) do
        if r:GetObjectType() == "Texture" and draws(r) then
            local l, right, t, b = clip.Screen(r)
            if l then out[#out + 1] = { r = r, l = l, right = right, t = t, b = b } end
        end
    end
    for _, c in ipairs({ f:GetChildren() }) do textures(c, out) end
    return out
end

-- Whether the topmost piece at (x, y), screen units, on f or a frame in it is of a ring on one of shells.
local function ringOnTop(f, shells, x, y)
    local top
    for _, a in ipairs(textures(f, {})) do
        if x > a.l and x < a.right and y > a.b and y < a.t and (not top or order(a.r) > order(top)) then top = a.r end
    end
    for _, s in ipairs(shells) do for _, t in pairs((W.ownPieces(s))) do if t == top then return true end end end
    return false
end

-- What shows of Daylight UI's in the border of shell s on frame f: a list of texts.
local function leftovers(s, f)
    local o = W.own(s)
    local es = s:GetEffectiveScale()
    local _, _, _, sb = clip.Screen(s)
    local l, r, t, b = clip.Screen(o.at)            -- where the ring starts: past the shell's edge by the rows that lie outside it
    local T4, W2 = o.T * es + sb - b, o.W * es
    local ring, skirt = W.ownPieces(s)
    local mine, back = {}, { [s.bg] = true }
    for _, x in pairs(ring) do mine[x] = true end
    for _, x in pairs(skirt) do back[x] = true end
    for _, x in ipairs(type(f.wash) == "table" and f.wash or {}) do back[x] = true end
    local names = {}
    for _, set in ipairs({ W.pieces(s) }) do for k, x in pairs(set) do names[x] = k end end
    for _, k in ipairs({ "light", "wash" }) do
        for _, x in ipairs(type(f[k]) == "table" and f[k] or {}) do names[x] = k end
    end
    names[f.light or false], names[s.tipLight or false] = "light", "light"
    local all, out = textures(f, {}), {}
    local function check(edge, k, d, x, y)
        local top, first
        for _, a in ipairs(all) do
            if x > a.l and x < a.right and y > a.b and y < a.t then
                if d < W2 then
                    if not top or order(a.r) > first then top, first = a.r, order(a.r) end
                elseif not (back[a.r] or mine[a.r]) then
                    out[#out + 1] = ("%s at %.2f, %.1f in: %s"):format(edge, k, d, names[a.r] or "?")
                end
            end
        end
        if d < W2 and not mine[top] then out[#out + 1] = ("%s at %.2f, %.1f in: %s over the ring"):format(edge, k, d, names[top] or "?") end
    end
    for _, d in ipairs({ W2 * 0.25, W2 * 0.75, W2 + (T4 - W2) * 0.25, W2 + (T4 - W2) * 0.75 }) do
        for _, k in ipairs({ 0.15, 0.35, 0.6, 0.85 }) do
            if d < T4 then
                check("top", k, d, l + (r - l) * k, t - d)
                if not o.tab then check("bottom", k, d, l + (r - l) * k, b + d) end
                check("left", k, d, l + d, b + (t - b) * k)
                check("right", k, d, r - d, b + (t - b) * k)
            end
        end
    end
    return out
end

local function clean(s, f, what)
    T.truthy(s and s:IsVisible(), what .. ": the shell shows")
    local bad = leftovers(s, f)
    T.eq(#bad, 0, what .. ": " .. table.concat(bad, "; "))
end

local function lights(s)
    local out = {}
    for i, t in ipairs(W.light(s)) do
        out[i] = table.concat({ tostring(t:GetParent()), tostring(t:IsShown()), tostring(t:IsVisible()), tostring(t:GetHeight()),
            table.concat({ t:GetDrawLayer() }, ","), table.concat({ t:GetVertexColor() }, ","), tostring(t:GetNumPoints()) }, "|")
    end
    return out
end

local function sameLook(a, b, what)
    for k, v in pairs(a) do T.eq(b[k], v, what .. ": " .. k) end
    for k in pairs(b) do T.truthy(a[k] ~= nil, what .. ": " .. k .. " is new") end
end

local function noErrors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

local WHO = {
    { "a friendly priest", { name = "Epictitus", class = "PRIEST", isPlayer = true } },
    { "a hostile player", { name = "Grob", class = "WARRIOR", isPlayer = true, reaction = 2 } },
    { "a creature", { name = "Ridgeback Boar", isPlayer = false, reaction = 2, health = 31, maxHealth = 100, level = 23 } },
}

local function hover(unit)
    stub.units.mouseover = unit
    local tip = W.fill(2, { unit.name, "Level 42" }, function(t) t.__unit = "mouseover" end)
    W.update(tip)
    stub.RunTimers()
    return tip
end

local function shellOf(TT, style, tip)
    if style == "rich" then
        local p = TT.RichPanel.Get(tip)
        return p.shell, p
    end
    return TT.Tooltip.Shell(tip), tip
end

for _, style in ipairs({ "rich", "simple", "verysimple" }) do
    for _, own in ipairs({ false, true }) do
        T.test("tooltip edge: " .. style .. (own and ", the tooltips' own 4 px border" or "") .. ", players, a creature, an item", function()
            local DUI, ns, TT = owner(style, own)
            if own then DUI:Set("Tooltip", "frameStyle.borderPx", 4) end
            switch(ns, true)
            for _, w in ipairs(WHO) do
                local tip = hover(w[2])
                local s, f = shellOf(TT, style, tip)
                at(f, 330, 150)
                clean(s, f, w[1])
                tip:Hide()
            end
            local tip = W.fill(0, { "Robe of the Evening Star", "Chest" })
            W.update(tip)
            stub.RunTimers()
            local s, f = shellOf(TT, style, tip)
            at(f, 330, 150)
            clean(s, f, "an item")
            noErrors()
        end)
    end

    T.test("tooltip edge: " .. style .. " gets every one of Daylight UI's pieces back", function()
        local DUI, ns, TT = owner(style)
        local tip = hover(WHO[1][2])
        local s, f = shellOf(TT, style, tip)
        at(f, 330, 150)
        local light = f.light and f.light[1] or s.tipLight
        local before, colors, lit = W.look(f), W.colors(s), lights(s)
        T.truthy(style == "simple" or draws(light), "fixture: the light along the top")
        switch(ns, true)
        clean(s, f, "dressed")
        switch(ns, false)
        sameLook(before, W.look(f), "given back")
        sameLook(colors, W.colors(s), "its border's colors")
        sameLook(lit, lights(s), "the light along the top")
        noErrors()
    end)
end

T.test("tooltip edge: a compare tooltip and its tab", function()
    for _, style in ipairs({ "simple", "verysimple" }) do
        local DUI, ns, TT = owner(style)
        local shop = ShoppingTooltip1
        at(shop, 330, 150)
        local h = shop.CompareHeader
        h:ClearAllPoints()
        h:SetPoint("BOTTOMLEFT", shop, "TOPLEFT", 0, 0)
        function h:GetWidth() return 70 end
        function h:GetHeight() return 18 end
        shop:Show()
        h:Show()
        switch(ns, true)
        clean(TT.Tooltip.HeaderShell(shop), h, style .. ", the tab")
        local box, tab = TT.Tooltip.Shell(shop), TT.Tooltip.HeaderShell(shop)
        local l, _, t = clip.Screen(box)
        local px = ns.Geometry.Px(UIParent, 1) * UIParent:GetEffectiveScale()
        for _, x in ipairs({ 20, 150 }) do
            T.truthy(ringOnTop(shop, { box, tab }, l + x, t + px / 2), style .. ": the tooltip's top row, unbroken " .. x .. " in")
        end
        TT.Tooltip.Colors(shop, { 0.64, 0.21, 0.93 })
        clean(TT.Tooltip.HeaderShell(shop), h, style .. ", the tab in a quality's color")
    end
    noErrors()
end)

T.test("tooltip edge: in a fight, the pill and the frame-only card", function()
    local DUI, ns, TT = owner("rich")
    switch(ns, true)
    local tip = W.fill(4, { "Ox Bones", "Quest item" }, function() GameTooltipTextLeft1:SetText(stub.Secret("Ox Bones")) end)
    W.update(tip)
    stub.RunTimers()
    local p = TT.RichPanel.Get(tip)
    T.truthy(p.chrome, "fixture: the frame only")
    at(p, 330, 150)
    clean(p.shell, p, "the frame-only card")
    tip:Hide()
    DUI:Set("Tooltip", "pill", "combat")
    stub.RunTimers()
    stub.EnterCombat()
    for _, w in ipairs(WHO) do
        hover(w[2])
        local f = _G.DaylightUITooltipPill
        at(f, 224, 46)
        clean(f.shell, f, w[1])
    end
    stub.LeaveCombat()
    noErrors()
end)

T.test("tooltip edge: the light's run along a card's top does not show", function()
    local DUI, ns, TT = owner("rich")
    switch(ns, true)
    local tip = hover(WHO[1][2])
    local p = TT.RichPanel.Get(tip)
    TT.RichPanel.Sweep(p, { 1, 1, 1 })
    T.truthy(p.sweep:IsShown(), "fixture: it runs")
    T.falsy(p.sweep.halves[1]:IsVisible() or p.sweep.halves[2]:IsVisible(), "out of sight")
    noErrors()
end)

T.test("tooltip edge: the Settings Preview's sample, its look switched", function()
    local DUI, ns = owner("simple")
    ns.mod.db.tooltips.enabled = true
    ns.Workspace.Open("tooltips")
    for _, style in ipairs({ "simple", "verysimple", "rich", "verysimple" }) do
        DUI:Set("Tooltip", "style", style)
        stub.RunTimers()
        ns.Workspace.Open("tooltips")
        local last = ns.WorkspaceTooltipPreview.Last()
        T.truthy(last.shell:IsVisible(), "fixture: the sample shows")
        for _, t in ipairs(W.light(last.shell)) do T.falsy(t:IsVisible(), style .. ": no light along the top") end
    end
    noErrors()
end)
