local stub = require("stub")

-- Shared checks for the Chromatic window on Daylight UI's other windows (docs/tasks/p3-window-reach.yaml):
-- load a fake world with PenUltimate UI, switch the windows, and compare a window as Daylight UI drew it
-- with the window after PenUltimate UI gives it back.

local R = {}

-- Daylight UI and PenUltimate UI loaded on before (a world's setup); version is DUI.VERSION.
function R.load(before, opts)
    opts = opts or {}
    local DUI, ns = stub.LoadPlugin({ module = true, bags = opts.bags, game = opts.game, before = function()
        stub.addonMeta.DaylightUI = { Version = opts.version or require("pu_harness").PIN.version }
        before()
    end })
    stub.RunTimers()
    return DUI, ns
end

-- One windows setting, written by the public route the Windows page writes with
-- (Daylight.SetOwn). In a fight Daylight UI holds the setting's callback until the fight ends
-- (Core.lua 1050-1052).
function R.set(ns, key, v)
    T.truthy(ns.Daylight.SetOwn("windows." .. key, v), "the write of " .. key .. " took")
    stub.RunTimers()
end

function R.noErrors()
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end

function R.vc(t) return { t:GetVertexColor() } end

function R.near(a, b, what)
    for i = 1, 3 do T.near(a[i], b[i], 1e-6, what) end
end

function R.shell(DUI, f) return DUI.Style.GetShell(f) end

local function anchors(r)
    local out = {}
    for i = 1, r:GetNumPoints() do
        local p, rel, relP, x, y = r:GetPoint(i)
        out[#out + 1] = { p, rel or "parent", relP, x or 0, y or 0 }
    end
    return out
end

-- Every region and child frame under f: shown, alpha, size, anchors, and a seen texture's vertex
-- color and gradient, keyed by path. A region's drawn says it shows with every frame from f down to it
-- (a mask draws nothing itself).
-- skip: frames left out.
function R.snap(f, skip)
    local out = {}
    local function walk(frame, path, up)
        if skip and skip[frame] then return end
        for i, r in ipairs({ frame:GetRegions() }) do
            local e = { r:IsShown(), r:GetAlpha(), r:GetWidth(), r:GetHeight(), anchors(r) }
            e.drawn = up and r:IsShown() == true and r:GetAlpha() > 0 and r:GetObjectType() ~= "MaskTexture"
            if r:GetObjectType() == "Texture" and r:IsVisible() then
                e[#e + 1] = { r:GetVertexColor() }
                local g = r.__gradient
                e[#e + 1] = g and { g[2].r, g[2].g, g[2].b, g[2].a or 1, g[3].r, g[3].g, g[3].b, g[3].a or 1 } or "flat"
            end
            out[path .. "/r" .. i] = e
        end
        for i, c in ipairs({ frame:GetChildren() }) do
            local p = path .. "/c" .. i
            if not (skip and skip[c]) then
                out[p] = { c:IsShown(), c:GetAlpha(), c:GetWidth() or 0, c:GetHeight() or 0, anchors(c),
                    c.IsMouseEnabled and c:IsMouseEnabled() or false }
            end
            walk(c, p, up and c:IsShown() == true)
        end
    end
    walk(f, "", true)
    return out
end

local function same(a, b, what)
    if type(a) == "table" and type(b) == "table" then
        T.eq(#b, #a, what .. " count")
        for j = 1, #a do same(a[j], b[j], what .. "." .. j) end
    elseif type(a) == "number" then
        T.near(b, a, 1e-6, what)
    else
        T.eq(b, a, what)
    end
end

-- after matches before, and no region made since is drawn.
function R.sameSnap(before, after, what)
    for k, v in pairs(before) do
        local w = after[k]
        T.truthy(w ~= nil, what .. ": " .. k .. " still there")
        for i, x in ipairs(v) do same(x, w[i], what .. ": " .. k .. " field " .. i) end
    end
    for k, w in pairs(after) do
        T.falsy(before[k] == nil and w.drawn, what .. ": " .. k .. " was not there before and is still drawn")
    end
end

-- The window as Daylight UI drew it, PenUltimate UI's body left out.
function R.snapOf(ns, f)
    local b = ns.Windows.Body(f)
    return R.snap(f, b and { [b] = true } or nil)
end

-- Ground b draws nothing itself: its art is host's own textures, which lie under host's child frames
-- whatever levels the client gives those, and in the lowest layers of host's own.
function R.under(b, host, what)
    T.eq(#{ b:GetRegions() }, 0, what .. ": no art on the ground's own frame")
    T.eq(b.housing.view.layer, host, what .. ": the border is the host's own")
    if b.housing.well then
        T.eq(b.housing.well:GetParent(), host, what .. ": the background is the host's own")
        local layer, sub = b.housing.well:GetDrawLayer()
        T.eq(layer .. sub, "BACKGROUND-8", what .. ": under the host's other textures")
    end
    if b.shade.top then T.eq(b.shade.top:GetParent(), host, what .. ": the inner shadow is the host's own") end
end

-- The look window f should wear: { body, border, shadow, rule, shadowSize, borderSize } alphas
-- and sizes, its accent the player's class color.
function R.dressedAs(DUI, ns, f, want, what)
    what = what or (f:GetName() or "window")
    T.eq(R.shell(DUI, f):IsShown(), false, what .. ": Daylight UI's shell hidden")
    local b = ns.Windows.Body(f)
    T.truthy(b and b:IsShown(), what .. ": PenUltimate UI's body")
    R.under(b, f, what)
    T.falsy(b:IsMouseEnabled(), what .. ": the body takes no clicks")
    local well = R.vc(b.housing.well)
    R.near(well, ns.Style.Hex("161819"), what .. ": background #161819")
    T.near(well[4], want.body, 1e-6, what .. ": background opacity")
    local accent = R.classColor(ns)
    R.near(R.vc(f.rule), accent, what .. ": header rule in the class color")
    T.near(R.vc(f.rule)[4], want.rule, 1e-6, what .. ": header rule opacity")
    T.near(R.vc(f.topLine)[4], 0, 1e-6, what .. ": no top line")
    local top = b.shade.top
    T.truthy(top and top:IsShown(), what .. ": inner shadow")
    T.near(top.__gradient[3].a, want.shadow, 1e-6, what .. ": inner shadow opacity")
    T.near(top:GetHeight(), ns.Geometry.Px(b, want.shadowSize), 1e-6, what .. ": inner shadow depth")
end

-- The player's class color as the Chromatic window's accent.
function R.classColor(ns)
    local class = select(2, UnitClass("player"))
    return ns.Style.WindowValues(function() end, class).rule.color
end

-- Daylight UI's look on window f, as found: the shell shown, PenUltimate UI's body hidden.
function R.native(DUI, ns, f, what)
    T.eq(R.shell(DUI, f):IsShown(), true, what .. ": Daylight UI's shell")
    local b = ns.Windows.Body(f)
    T.truthy(b == nil or not b:IsShown(), what .. ": no PenUltimate UI body")
end

-- A closed host window is dressed as it shows (docs/tasks/p3-window-reach.yaml design 5): window
-- o, closed, shows dressed and is closed again. Returns o's body alpha while shown.
function R.dressedOnShow(DUI, ns, o, what)
    local was = o:IsShown()
    if not was then o:Show() end
    T.eq(R.shell(DUI, o):IsShown(), false, what .. ": the shell hidden")
    local b = ns.Windows.Body(o)
    T.truthy(b and b:IsShown(), what .. ": PenUltimate UI's body")
    local a = R.vc(b.housing.well)[4]
    if not was then o:Hide() end
    return a
end

R.MAJOR = { body = 0.75, rule = 0.40, shadow = 0.26, shadowSize = 16 }
R.NPC = { body = 0.75, rule = 0.40, shadow = 0.26, shadowSize = 16 }

-- The standard round for one window: dressed on, its own switch off gives it back as Daylight UI
-- drew it while another host stays dressed, on again dresses it, the windows off give it back,
-- and a version check lost while on gives it back with no paint left. open() shows the window and
-- returns it (twice before the baseline, so a fade an opening starts is in it); other() returns
-- another dressed host window or nil; settle() runs after each switch (the window's motion).
function R.round(DUI, ns, id, open, want, other, settle)
    local set = R.set
    if settle then
        set = function(...)
            R.set(...)
            settle()
        end
    end
    open()
    local f = open()
    if settle then settle() end
    local before = R.snapOf(ns, f)
    set(ns, "enabled", true)
    R.dressedAs(DUI, ns, f, want, id)
    set(ns, ns.Style.WindowSwitch(id), false)
    R.native(DUI, ns, f, id .. " switched off")
    R.sameSnap(before, R.snapOf(ns, f), id .. " switched off")
    T.eq(ns.Windows.Pending(), 0, id .. ": nothing owed")
    T.truthy(DUI.APIReport.Painting("window"), id .. ": the paint still runs for the other windows")
    local o = other and other()
    if o then R.dressedOnShow(DUI, ns, o, id .. ": another window stays dressed") end
    set(ns, ns.Style.WindowSwitch(id), true)
    R.dressedAs(DUI, ns, f, want, id .. " on again")
    set(ns, "enabled", false)
    R.native(DUI, ns, f, id .. " windows off")
    R.sameSnap(before, R.snapOf(ns, f), id .. " windows off")
    T.falsy(DUI.APIReport.Painting("window"), id .. ": no painter left")
    T.eq(ns.Windows.Pending(), 0, id .. ": nothing owed off")
    set(ns, "enabled", true)
    R.dressedAs(DUI, ns, f, want, id .. " on")
    DUI.API.minor = 31
    set(ns, "bodyAlpha", 0.5)
    T.eq(ns.Windows.State(), "off", id .. ": an unchecked version dresses nothing")
    R.native(DUI, ns, f, id .. " version lost")
    R.sameSnap(before, R.snapOf(ns, f), id .. " version lost")
    T.falsy(DUI.APIReport.Painting("window"), id .. ": the paint stopped")
    T.eq(ns.Windows.Pending(), 0, id .. ": nothing owed after the version loss")
    R.noErrors()
end

return R
