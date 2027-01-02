local stub = require("stub")
local R = require("reach")

-- Shared checks for the Professions window's and the Spellbook's parts (docs/tasks/p3-parts-lists.yaml).

local L = {}

function L.frame(n)
    for _ = 1, n or 1 do
        stub.RunTimers()
        DaylightUI.Win.Followers.Tick()
        local d = DaylightUI.Win.Feel.Driver()
        if d then stub.RunOnUpdate(d, 1 / 30) end
        local m = DaylightUI.Motion.Driver()
        if m then stub.RunOnUpdate(m, 1 / 30) end
    end
end

function L.px(r, n)
    local _, h = GetPhysicalScreenSize()
    return n * 768 / h / r:GetEffectiveScale()
end

function L.paints(t, rgb, a, what)
    T.truthy(t and t:IsShown(), what .. ": shown")
    R.near(R.vc(t), rgb, what .. " color")
    T.near(R.vc(t)[4], a, 1e-6, what .. " opacity")
end

-- The pieces a stack shows that pass test.
function L.pieces(stack, test)
    local out = {}
    for _, p in ipairs(stack.pieces) do if p:IsShown() and test(p) then out[#out + 1] = p end end
    return out
end

function L.lines(stack) return L.pieces(stack, function(p) return p.lineSpec ~= nil end) end
function L.sections(stack) return L.pieces(stack, function(p) return p.isSection == true end) end

function L.line(stack, name)
    for _, l in ipairs(L.lines(stack)) do if l.name:GetText() == name then return l end end
end

function L.section(ns, p, what)
    T.eq(p.line:IsShown(), false, what .. ": Daylight UI's line hidden")
    L.paints(ns.Windows.Overlay(p.line), R.classColor(ns), 0.40, what .. ": rule")
end

-- PenUltimate UI's housing on a Daylight UI button.
function L.housing(b)
    for _, c in ipairs({ b:GetChildren() }) do if rawget(c, "tint") then return c end end
end

function L.button(ns, b, what)
    local o = L.housing(b)
    T.truthy(o and o:IsShown(), what .. ": housing")
    T.eq(b.outline:IsShown(), false, what .. ": Daylight UI's outline hidden")
    local k = b:IsEnabled() and 1 or 0.42
    L.paints(o.well, ns.Style.Hex("161819"), 0.85 * k, what .. ": background")
    T.near(R.vc(o.edges.left)[4], 0.45 * k, 1e-6, what .. ": border 45%")
end

function L.picked(ns, l, what)
    local accent = R.classColor(ns)
    L.paints(l.pick, accent, 0.21, what .. ": wash")
    L.paints(l.pickEdge, accent, 1, what .. ": edge")
    T.near(l.pickEdge:GetWidth(), L.px(l, 3), 1e-6, what .. ": edge 3 px")
    local _, rel = l.pickEdge:GetPoint(1)
    T.eq(rel, l.pick, what .. ": the edge rides the wash")
end

function L.tab(ns, b, what)
    L.paints(b.line, R.classColor(ns), 1, what .. ": line")
    T.isnil(b.line.__gradient, what .. ": one color")
    T.near(b.lineRest:GetHeight(), L.px(b, 3), 1e-6, what .. ": 3 px")
end

-- A row's hover wash, entered and left through its own scripts.
function L.hovers(ns, row, hi, what)
    row:GetScript("OnEnter")(row)
    L.frame(30)
    T.eq(hi:IsShown(), false, what .. ": Daylight UI's wash held")
    L.paints(ns.Windows.StandIn(hi), R.classColor(ns), 0.12, what .. ": hover")
    row:GetScript("OnLeave")(row)
    L.frame(30)
    T.eq(ns.Windows.StandIn(hi):IsShown(), false, what .. ": gone with the pointer")
    if GameTooltip then GameTooltip:Hide() end
end

-- A search box: its housing, the sweep of its focus line in the class color, and back.
function L.search(ns, e, what)
    local o = ns.Windows.Field(e)
    T.truthy(o and o:IsShown(), what .. ": housing")
    for _, k in ipairs({ "bg", "edge", "lit" }) do T.eq(e[k]:IsShown(), false, what .. ": Daylight UI's " .. k .. " hidden") end
    local line = o.line.top
    T.falsy(line:IsShown(), what .. ": no focus line at rest")
    local enter, lost = e:GetScript("OnEditFocusGained"), e:GetScript("OnEditFocusLost")
    e:SetFocus()
    if not o.m.on then enter(e) end
    T.eq(o.m.on, true, what .. ": active")
    T.truthy(o.m.k < 1, what .. ": the lines ease in")
    local driver = L.stepper()
    local last = o.m.k
    for _ = 1, 20 do
        driver(0.03)
        T.truthy(o.m.k >= last, what .. ": they only brighten")
        last = o.m.k
    end
    T.eq(o.m.k, 1, what .. ": all the way")
    R.near(R.vc(line), R.classColor(ns), what .. ": in the class color")
    T.truthy(line:IsShown(), what .. ": the focus line")
    e:ClearFocus()
    if o.m.on then lost(e) end
    for _ = 1, 20 do driver(0.03) end
    T.eq(o.m.k, 0, what .. ": dormant")
    T.falsy(line:IsShown(), what .. ": the line gone")
end

-- Runs the fields' step frame.
function L.stepper()
    return function(dt)
        local f = DaylightUI and L.ns.Windows.FieldDriver()
        local run = f and f:GetScript("OnUpdate")
        if run then run(f, dt) end
    end
end

-- Opens the page twice, takes it as Daylight UI drew it, and compares it after the window's switch
-- and after the windows go off.
function L.gives(ns, id, f, what)
    L.frame(90)
    local before = R.snapOf(ns, f)
    local switch = ns.Style.WindowSwitch(id)
    for _, key in ipairs({ switch, "enabled" }) do
        R.set(ns, "enabled", true)
        R.set(ns, switch, true)
        L.frame(30)
        R.set(ns, key, false)
        L.frame(30)
        R.sameSnap(before, R.snapOf(ns, f), what .. ", " .. key .. " off")
        T.eq(ns.Windows.Pending(), 0, what .. ": nothing owed")
    end
    R.noErrors()
end

-- No call that would reach another player or the guild.
local SENDS = { "Invite", "Promote", "Demote", "Remove", "Note", "MOTD", "InfoText", "SendMessage", "Tell", "Accept", "Decline",
    "Ignore", "Pinned", "Subgroup", "Convert", "Assistant", "SetLeader", "Report" }

function L.sendsNothing(calls)
    for _, c in ipairs(calls) do
        for _, word in ipairs(SENDS) do T.falsy(c.kind:find(word, 1, true) and not c.kind:find("^Get"), c.kind .. " never called") end
    end
end

function L.count(fn)
    local n = 0
    if jit then jit.flush(); jit.off() end
    debug.sethook(function() n = n + 1 end, "", 100)
    fn()
    debug.sethook()
    if jit then jit.on() end
    return n * 100
end

return L
