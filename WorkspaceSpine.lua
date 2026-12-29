-- The settings window's Reference Spine (Study 059-J): one left accordion of destination
-- groups, one group open at a time, and a rail marker on the active row. The marker glides on
-- Construct.Elastic in 320 ms, retargets from the span it has drawn, and draws at its target at
-- once with Daylight UI's motion off. Groups open and close at once.
--
-- Pure parts (the order, the rows, the tallest accordion, the marker's span) take plain
-- inputs, so the tests can drive them without a window. Workspace.lua owns the window and
-- calls Spine.New, Layout, SetItems and SetCurrent.

local _, ns = ...
if not ns.ready then return end

local Construct, Render, Style, Layout, Geometry = ns.Construct, ns.Render, ns.Style, ns.Layout, ns.Geometry

local Spine = {}
ns.WorkspaceSpine = Spine

local floor, ceil, max, min, abs = math.floor, math.ceil, math.max, math.min, math.abs

-- 059-J's destination groups in its order (059-J.html and 059-D-R3.html, const N). Each item is
-- a module id. An id no module registers is a destination PinnoUI has not built: it is hidden,
-- and a group with nothing shown is hidden. Portraits, Totems and Druid bars have no
-- 059-J destination of their own; they stay reachable after the unit frames.
Spine.GROUPS = {
    -- Indexed, so the ownership scan does not read "general", "profiles" as a Daylight UI setting.
    { id = "general", label = "General", items = { [1] = "general", [2] = "profiles" } },
    { id = "units", label = "Unit frames",
      items = { "player", "target", "targettarget", "focus", "focustarget", "pet", "arena", "party", "raid", "portraits", "totems", "druidbars" } },
    { id = "combat", label = "Combat", items = { "actionbars", "plates" } },
    { id = "auras", label = "Buffs & Auras", items = { "buffs", "unitauras" } },
    { id = "info", label = "Info & Chat",
      items = { "minimap", "databar", "datatexts", "xp", "meters", "threat", "chat", "tooltips", "banners", "afk" } },
    { id = "quests", label = "Quests", items = { "questtracker", "questjournal" } },
    { id = "windows", label = "Windows", items = { "character", "bags", "professions", "npc", "windows" } },
}

-- The destinations with no page of their own yet, by id, with 059-J's name.
Spine.UNBUILT = {
    unitauras = "Unit auras", datatexts = "Data texts",
    questtracker = "Quest tracker", questjournal = "Quest journal",
    character = "Character", bags = "Bags & bank", professions = "Professions", npc = "NPC window",
}

-- Sizes in px at scale 1: a group head, a module row, a module row's indent, the marker's inset
-- from the band's sides, the marker's accent line, the chevron, the gap after a group and a
-- label's pad. Heads and rows match Daylight UI's rail (Options/Nav.lua GROUP_H 28, PAGE_H 24)
-- at the owner's 1.2 px per UI unit; the rest are 1.2 times the 059-J ones
-- (docs/tasks/p3-settings-scale.yaml).
Spine.ROW = { head = 34, item = 29, indent = 14, inset = 10, line = 2, chevron = 8, gap = 5, labelPad = 10 }

-- The marker's glide (059-J railDuration): 320 ms, 0 with motion off.
Spine.DURATION = 320

-- == Pure ==

-- The group a module id sits in, and its place there; the General group for an id not listed.
function Spine.GroupOf(id)
    for gi, g in ipairs(Spine.GROUPS) do
        for ii, item in ipairs(g.items) do
            if item == id then return gi, ii end
        end
    end
    return 1, math.huge
end

-- The id of the group a module id sits in.
function Spine.GroupId(id)
    return Spine.GROUPS[(Spine.GroupOf(id))].id
end

-- A group's label by its id.
function Spine.GroupLabel(gid)
    for _, g in ipairs(Spine.GROUPS) do
        if g.id == gid then return g.label end
    end
    return gid
end

-- The ids in spine order: by group, then by place in the group, then as given.
function Spine.Order(ids)
    local keyed = {}
    for i, id in ipairs(ids) do
        local g, p = Spine.GroupOf(id)
        keyed[i] = { id = id, g = g, p = p, i = i }
    end
    table.sort(keyed, function(a, b)
        if a.g ~= b.g then return a.g < b.g end
        if a.p ~= b.p then return a.p < b.p end
        return a.i < b.i
    end)
    local out = {}
    for i, k in ipairs(keyed) do out[i] = k.id end
    return out
end

-- The shown groups for the shown ids (in spine order): { { group = gi, id, label, items } }.
function Spine.Shown(ids)
    local out, at = {}, {}
    for _, id in ipairs(Spine.Order(ids)) do
        local gi = Spine.GroupOf(id)
        if not at[gi] then
            local g = Spine.GROUPS[gi]
            at[gi] = { group = gi, id = g.id, label = g.label, items = {} }
            out[#out + 1] = at[gi]
        end
        local items = at[gi].items
        items[#items + 1] = id
    end
    return out
end

-- The rows with the group open (its id, or nil), from y 0 at scale s: { kind ("head" or
-- "item"), id, group (its id), y, h }, whole px.
function Spine.Rows(ids, open, s)
    local R = Spine.ROW
    local head, item, gap = Layout.Px(R.head, s), Layout.Px(R.item, s), Layout.Px(R.gap, s)
    local rows, y = {}, 0
    for _, g in ipairs(Spine.Shown(ids)) do
        rows[#rows + 1] = { kind = "head", id = g.id, group = g.id, y = y, h = head }
        y = y + head
        if g.id == open then
            for _, id in ipairs(g.items) do
                rows[#rows + 1] = { kind = "item", id = id, group = g.id, y = y, h = item }
                y = y + item
            end
        end
        y = y + gap
    end
    return rows, y
end

-- The tallest the accordion stands at scale s: every shown head with the largest group open.
function Spine.Tallest(ids, s)
    local tallest = 0
    for _, g in ipairs(Spine.Shown(ids)) do
        local _, h = Spine.Rows(ids, g.id, s)
        tallest = max(tallest, h)
    end
    if tallest == 0 then
        local _, h = Spine.Rows(ids, nil, s)
        tallest = h
    end
    return tallest
end

-- The row the marker sits on: the current module's row while its group is open, else its
-- group's head. Index into rows, or nil.
function Spine.ActiveRow(rows, current, open)
    for i, r in ipairs(rows) do
        if r.kind == "item" and r.id == current then return i end
    end
    local gid = Spine.GroupId(current)
    if gid == open then return nil end
    for i, r in ipairs(rows) do
        if r.kind == "head" and r.id == gid then return i end
    end
end

-- The marker's span { top, bottom } on row r (059-J selectedSpan: 2 px in from each edge, at s).
function Spine.SpanOf(r, s)
    if not r then return nil end
    local e = Layout.Px(2, s)
    return { r.y + e, r.y + r.h - e }
end

-- The marker's span at ms into a glide from `from` to `to` over duration (Construct.Elastic),
-- whole px with at least 1 px drawn.
function Spine.SpanAt(m, ms)
    if not m then return nil end
    if (m.duration or 0) <= 0 then return { m.to[1], m.to[2] } end
    local a, b = Construct.ElasticSnap(ms, m.from, m.to, m.duration)
    return { a, b }
end

-- The glide's duration now: Spine.DURATION, or 0 with Daylight UI's motion off.
function Spine.Duration(motionOn)
    local on
    if motionOn then on = motionOn() else on = ns.Daylight and ns.Daylight.MotionOn and ns.Daylight.MotionOn() end
    return on == false and 0 or Spine.DURATION
end

-- == Drawing ==

-- The spine's own colors by tint name (059-J .accordion-chevron, .accordion-inner:before).
local COLORS = { dim = Style.SHELL.muted, spineEdge = Style.SHELL.edge, rule = Style.SHELL.spineRule.color }

local function inContext(list, accent)
    local ctx = Style.PanelContext(COLORS, accent)
    for i, it in ipairs(list) do ctx[i] = it end
    return ctx
end

local function item(host, key, tint, x, y, w, h, alpha, layer, sub)
    return { key = key, host = host, role = "body", layer = layer, sub = sub, x = x, y = y, w = w, h = h,
        alpha = alpha, tint = { a = tint } }
end

-- The marker w by h px (Shell.Marker's box in the accent), drawn in its own frame; the list
-- stretches down with it.
function Spine.MarkerList(w, h, s)
    if w <= 0 or h <= 0 then return {} end
    local list = {}
    ns.Shell.Marker(function(key, x, y, iw, ih, alpha, sub, o)
        if iw <= 0 or ih <= 0 then return end
        local it = item("marker", key, "accent", x, y, iw, ih, alpha, "BACKGROUND", 3 + sub)
        if o then it.grad, it.file = o.grad, o.file end
        list[#list + 1] = it
    end, 0, 0, w, h, Layout.Px(Spine.ROW.line, s), s)
    return list
end

-- Chevrons on the heads (pointing right when closed, down when open), a rule between groups, the guide line beside an
-- open group's rows, and the focus line around the focused row.
local function staticList(sp)
    local g = sp.geo
    local list = {}
    if not g then return list end
    local P = function(n) return Layout.Px(n, g.s) end
    local x, y, w = g.x, g.y, g.w
    local cv = P(Spine.ROW.chevron)
    local half = floor(cv / 2)
    local first, last
    for i, r in ipairs(sp.rows) do
        if r.kind == "head" then
            -- A V of 1 px steps pointing down when open, right when closed, centered in a cv box.
            local open = r.id == sp.open
            local tint, a = open and "accent" or "dim", open and 1 or 0.7
            local bx = x + w - P(Spine.ROW.inset) - P(Spine.ROW.labelPad) - cv
            local by = y + r.y + floor((r.h - cv) / 2)
            local lead = floor((cv - half - 1) / 2)
            -- The rule under the group before this one.
            if i > 1 then
                list[#list + 1] = item("static", "rule" .. i, "rule", x + P(Spine.ROW.inset), y + r.y - ceil(P(Spine.ROW.gap) / 2),
                    w - 2 * P(Spine.ROW.inset), 1, Style.SHELL.spineRule.alpha, "ARTWORK", 0)
            end
            for k = 0, half do
                if open then
                    list[#list + 1] = item("static", "c" .. i .. "a" .. k, tint, bx + k, by + lead + k, 1, 1, a, "ARTWORK", 1)
                    list[#list + 1] = item("static", "c" .. i .. "b" .. k, tint, bx + cv - 1 - k, by + lead + k, 1, 1, a, "ARTWORK", 1)
                else
                    list[#list + 1] = item("static", "c" .. i .. "a" .. k, tint, bx + lead + k, by + k, 1, 1, a, "ARTWORK", 1)
                    list[#list + 1] = item("static", "c" .. i .. "b" .. k, tint, bx + lead + k, by + cv - 1 - k, 1, 1, a, "ARTWORK", 1)
                end
            end
        elseif r.kind == "item" then
            first = first or r
            last = r
        end
    end
    if first then
        local gx = x + P(Spine.ROW.inset) + floor(P(Spine.ROW.indent) / 2)
        list[#list + 1] = item("static", "guide", "spineEdge", gx, y + first.y + P(3), 1,
            last.y + last.h - first.y - P(8), 1, "ARTWORK", 0)
    end
    local fr = sp.focusVisible and sp.engaged and Spine.FocusRow(sp)
    if fr then
        local r = sp.rows[fr]
        local fx, fy, fw, fh = x + P(Spine.ROW.inset), y + r.y, w - 2 * P(Spine.ROW.inset), r.h
        list[#list + 1] = item("static", "fT", "accent", fx, fy, fw, 1, 0.75, "OVERLAY", 2)
        list[#list + 1] = item("static", "fB", "accent", fx, fy + fh - 1, fw, 1, 0.75, "OVERLAY", 2)
        list[#list + 1] = item("static", "fL", "accent", fx, fy, 1, fh, 0.75, "OVERLAY", 2)
        list[#list + 1] = item("static", "fR", "accent", fx + fw - 1, fy, 1, fh, 0.75, "OVERLAY", 2)
    end
    return list
end

-- Puts the marker over span { a, b } (px from the rows' top), or hides it. Its art is drawn once
-- for a width, scale and accent, at a row's height; a glide only places its frame. The drawn span
-- is kept only once it is drawn.
function Spine.DrawMarker(sp, span)
    sp.draws = (sp.draws or 0) + 1
    local g, f = sp.geo, sp.marker
    if not (g and span) then
        f:Hide()
        sp.drawn = nil
        return
    end
    local ins = Layout.Px(Spine.ROW.inset, g.s)
    local w = g.w - 2 * ins
    if sp.artW ~= w or sp.artS ~= g.s or sp.artUnit ~= g.unit or sp.artAccent ~= sp.accent then
        local h = Layout.Px(Spine.ROW.item, g.s) - 2 * Layout.Px(2, g.s)
        local ctx = inContext(Spine.MarkerList(w, h, g.s), sp.accent)
        ctx.pinH, ctx.pinAtY = h, floor(h / 2)
        Render.Execute(sp.markerView, ctx)
        sp.artW, sp.artS, sp.artUnit, sp.artAccent = w, g.s, g.unit, sp.accent
    end
    local a, b = floor(span[1] + 0.5), floor(span[2] + 0.5)
    Geometry.AtUnit(f, sp.parent, Geometry.Px(f, 1), g.x + ins, g.y + a, w, max(1, b - a))
    if not f:IsShown() then f:Show() end
    sp.drawn = { span[1], span[2] }
end

function Spine.DrawStatic(sp)
    Render.Execute(sp.staticView, inContext(staticList(sp), sp.accent))
end

local function sameSpan(a, b)
    if not (a and b) then return a == b end
    return abs(a[1] - b[1]) < 0.1 and abs(a[2] - b[2]) < 0.1
end

-- A marker left off its target with no glide under way (a draw that raised) is drawn there
-- now. Reads the target already computed; computes none.
local function recover(sp)
    if sp.motion or not sp.target or sameSpan(sp.drawn, sp.target) then return end
    ns.Daylight.Run(Spine.DrawMarker, sp, sp.target)
end

-- == Motion ==

local function stop(sp)
    sp.motion = nil
    sp.driver:SetScript("OnUpdate", nil)
end

-- One frame of the glide: the span at the clock, drawn once; the driver stops at the target.
-- A draw that raises is reported once (Daylight.Run) and stops the driver too.
function Spine.Step(sp, elapsed)
    local m = sp.motion
    if not m then return stop(sp) end
    m.ms = m.ms + (elapsed or 0) * 1000
    local ok = ns.Daylight.Run(Spine.DrawMarker, sp, Spine.SpanAt(m, m.ms))
    if not ok or m.ms >= m.duration then stop(sp) end
end

-- Draws the marker at its target now and stops any glide (a held grip, motion turned off).
function Spine.Settle(sp)
    if not sp.motion then return end
    stop(sp)
    if sp.target then Spine.DrawMarker(sp, sp.target) end
end

-- Daylight UI's motion setting changed: with motion off a glide under way ends at its target
-- (059-J syncRailMotion).
function Spine.MotionChanged(sp)
    if sp.motion and Spine.Duration(sp.o.motionOn) <= 0 then Spine.Settle(sp) end
    recover(sp)
end

-- Moves the marker to the active row: glides from the span it has drawn, or draws at the target
-- at once (snap, the spine hidden, nothing drawn yet, or motion off). An unchanged target keeps
-- a glide under way while motion is on, and moves a marker a failed draw left elsewhere.
function Spine.Retarget(sp, snap)
    local to = Spine.SpanOf(sp.rows[Spine.ActiveRow(sp.rows, sp.current, sp.open) or 0], sp.geo and sp.geo.s)
    if not to then
        stop(sp)
        sp.target = nil
        Spine.DrawMarker(sp, nil)
        return
    end
    local old = sp.target
    local duration = (snap or not sp.drawn or not sp.parent:IsVisible()) and 0 or Spine.Duration(sp.o.motionOn)
    if not snap and sameSpan(old, to) then
        if sp.motion then
            if duration <= 0 then Spine.Settle(sp) end
            return
        end
        if sameSpan(sp.drawn, to) then return end
    end
    sp.target = to
    if duration <= 0 then
        stop(sp)
        Spine.DrawMarker(sp, to)
        return
    end
    local from = sp.motion and Spine.SpanAt(sp.motion, sp.motion.ms) or sp.drawn
    stop(sp)
    Spine.DrawMarker(sp, from)
    sp.motion = { from = { from[1], from[2] }, to = to, ms = 0, duration = duration }
    sp.driver:SetScript("OnUpdate", sp.step)
end

-- == Focus and keys ==

-- The focused row's index, or nil.
function Spine.FocusRow(sp)
    local f = sp.focus
    if not f then return nil end
    for i, r in ipairs(sp.rows) do
        if r.kind == f.kind and r.id == f.id then return i end
    end
end

-- Focus on a hidden row moves to its group's head, so it never stays where nothing is drawn.
local function keepFocus(sp)
    local f = sp.focus
    if not f or Spine.FocusRow(sp) then return end
    if f.kind == "item" then
        sp.focus = { kind = "head", id = Spine.GroupId(f.id) }
    end
    if not Spine.FocusRow(sp) then sp.focus = nil end
end

local function inCombat()
    local f = rawget(_G, "InCombatLockdown")
    return f and f() and true or false
end

-- Sets whether keys pass on to the game. True when the setting took, read back either way. Keys
-- that cannot be set to pass on turn the keyboard off, so no key is swallowed.
local function propagate(k, on)
    if inCombat() then return false end
    local ok = ns.Daylight.Run(k.SetPropagateKeyboardInput, k, on)
    local took = ok == true and k:GetPropagateKeyboardInput() == on
    if on and not took then k:EnableKeyboard(false) end
    return took
end

local function popupShown()
    local C = ns.Controls
    return C and C.PopupShown and C.PopupShown() or false
end

-- Whether the open list is this window's own (a Settings field's or menu's), not a chat tab's or
-- a meter header's.
local function popupOwned(sp)
    local C = ns.Controls
    return C and C.PopupIn and C.PopupIn(sp.parent) or false
end

-- The control holding the keys after a click on it (Controls.Focus), or nil.
local function controlFocused()
    local C = ns.Controls
    return C and C.Focused and C.Focused() or nil
end

-- The keyboard is on while its window is shown, no fight is on and nothing holds the spine's
-- input (Spine.Hold), and the spine is engaged, a control holds the keys or a dropdown's list is
-- open (Escape closes it); only once its keys are set to pass on. A fight drops it until the
-- fight ends (logic after Daylight UI's Windows/Keys.lua).
function Spine.ApplyKeys(sp)
    local k = sp.keys
    local want = not sp.held and (sp.engaged or popupShown() or controlFocused() ~= nil) and sp.parent:IsVisible()
        and not inCombat()
    if propagate(k, true) and want then
        k:EnableKeyboard(true)
    else
        k:EnableKeyboard(false)
    end
end

-- Takes keys from a click on row: focus there, no focus line until a key moves it. quiet leaves
-- the static art for the caller to draw.
function Spine.Engage(sp, kind, id, quiet)
    sp.focus = { kind = kind, id = id }
    sp.focusVisible = false
    if not sp.engaged then
        sp.engaged = true
        sp.keys:RegisterEvent("GLOBAL_MOUSE_DOWN")
    end
    Spine.ApplyKeys(sp)
    if not quiet then Spine.DrawStatic(sp) end
end

-- Holds the spine's input off while on (a Studio capture): no key is taken or used. Engagement
-- stays as the player left it, so a release meanwhile is kept and the keys come back only to a
-- spine still engaged.
function Spine.Hold(sp, on)
    sp.held = on and true or nil
    Spine.ApplyKeys(sp)
end

-- Lets the keys go. The focus is remembered for the next engage.
function Spine.Release(sp)
    if not sp.engaged then return end
    sp.engaged, sp.focusVisible = false, false
    sp.keys:UnregisterEvent("GLOBAL_MOUSE_DOWN")
    Spine.ApplyKeys(sp)
    Spine.DrawStatic(sp)
end

-- Opens group gid, or closes it when it is open. The marker follows.
function Spine.Toggle(sp, gid)
    sp.open = sp.open ~= gid and gid or nil
    Spine.Reflow(sp)
end

-- Activates row i: a head opens or closes, a module row selects its module.
local function activate(sp, i)
    local r = sp.rows[i]
    if not r then return end
    if r.kind == "head" then
        Spine.Toggle(sp, r.id)
    elseif sp.o.onSelect then
        sp.o.onSelect(r.id)
    end
end

-- A key on the spine's key frame. Returns true when the spine used it (it does not reach the
-- game). An open dropdown list comes first: Escape closes it, and a list of this window's own
-- takes its keys to move and pick (Controls.Key); every other key passes on, engaged or not, and
-- a list opened outside the window (a chat tab's, a meter header's) takes no key but Escape. Then a control holding the keys
-- takes its own; Escape lets it go and runs o.onEscape (the window closes). Without either, keys
-- are used only while engaged and not held; Escape lets the keys go and runs o.onEscape, so it
-- never reaches the game menu.
function Spine.Key(sp, key)
    if popupShown() then
        if popupOwned(sp) then return ns.Controls.Key(key, sp.parent) end
        if key ~= "ESCAPE" then return false end
        ns.Controls.ClosePopup()
        return true
    end
    if sp.held then return false end
    if controlFocused() then
        if ns.Controls.Key(key, sp.parent) then return true end
        if key ~= "ESCAPE" then return false end
        ns.Controls.Blur()
        Spine.Release(sp)
        if sp.o.onEscape then sp.o.onEscape() end
        return true
    end
    if not sp.engaged then return false end
    if key == "ESCAPE" then
        Spine.Release(sp)
        if sp.o.onEscape then sp.o.onEscape() end
        return true
    end
    local i, n = Spine.FocusRow(sp) or 1, #sp.rows
    if n == 0 then return false end
    local r = sp.rows[i]
    if key == "UP" or key == "DOWN" or key == "HOME" or key == "END" then
        local to = key == "UP" and max(1, i - 1) or key == "DOWN" and min(n, i + 1) or key == "HOME" and 1 or n
        sp.focus = { kind = sp.rows[to].kind, id = sp.rows[to].id }
    elseif key == "ENTER" or key == "SPACE" then
        sp.focus = { kind = r.kind, id = r.id }
        activate(sp, i)
    elseif key == "RIGHT" then
        if r.kind == "head" and sp.open ~= r.id then
            sp.focus = { kind = "head", id = r.id }
            Spine.Toggle(sp, r.id)
        elseif r.kind == "head" and sp.rows[i + 1] and sp.rows[i + 1].kind == "item" then
            sp.focus = { kind = "item", id = sp.rows[i + 1].id }
        end
    elseif key == "LEFT" then
        if r.kind == "item" then
            sp.focus = { kind = "head", id = r.group }
        elseif sp.open == r.id then
            sp.focus = { kind = "head", id = r.id }
            Spine.Toggle(sp, r.id)
        end
    else
        return false
    end
    sp.focusVisible = true
    keepFocus(sp)
    Spine.DrawStatic(sp)
    return true
end

-- == Window parts ==

-- Text colors: the current group's head and the current module's row in the text color, the other
-- heads in the accent, the other rows secondary; a hovered row lit.
local function paintLabels(sp)
    local curGroup = sp.current and Spine.GroupId(sp.current)
    local head, S = Style.AccentInk(), Style.SHELL
    for _, b in pairs(sp.buttons) do
        local on = (b.kind == "head" and b.id == curGroup) or (b.kind == "item" and b.id == sp.current)
        Render.TextColor(b.text, Style.Toward(b.kind == "head" and head or S.secondary, S.text, on and 1 or b.light or 0))
    end
end

local function button(sp, kind, id)
    local key = kind .. ":" .. id
    local b = sp.buttons[key]
    if b then return b end
    b = CreateFrame("Button", nil, sp.parent)
    b:SetFrameLevel(sp.parent:GetFrameLevel() + 3)
    b.kind, b.id = kind, id
    b.text = Render.Text(b, "GameFontHighlightSmall", Style.PANEL.dim)
    b.text:SetJustifyH("LEFT")
    if b.text.SetWordWrap then b.text:SetWordWrap(false) end
    b:SetScript("OnClick", function() Spine.Click(sp, kind, id) end)
    function b.Point(on, now)
        ns.Passage.Light(b, on, function(_, share)
            b.light = share
            paintLabels(sp)
        end, now)
    end
    b:SetScript("OnEnter", function()
        if ns.Controls then ns.Controls.ClearForeignTip(b) end
        b.Point(true)
    end)
    b:SetScript("OnLeave", function() b.Point(false) end)
    b:Hide()
    sp.buttons[key] = b
    return b
end

-- A click on a row, as the mouse gives it: a head opens or closes its group, a module row
-- selects its module; the spine then takes keys from there.
function Spine.Click(sp, kind, id)
    local reflows = sp.reflows
    Spine.Engage(sp, kind, id, true)
    Spine.Select(sp, kind, id)
    if sp.reflows == reflows then Spine.DrawStatic(sp) end
end

-- Selects as a click does, without taking keys or focus (the Studio's picks): a head opens or
-- closes its group, a module row selects its module.
function Spine.Select(sp, kind, id)
    if kind == "head" then
        Spine.Toggle(sp, id)
    elseif sp.o.onSelect then
        sp.o.onSelect(id)
    end
end

-- Places the rows' buttons and labels at the geometry the spine has now.
local function placeButtons(sp)
    local g = sp.geo
    for _, b in pairs(sp.buttons) do b.placed = false end
    if g then
        local P = function(n) return Layout.Px(n, g.s) end
        local ins, pad = P(Spine.ROW.inset), P(Spine.ROW.labelPad)
        for _, r in ipairs(sp.rows) do
            local b = button(sp, r.kind, r.id)
            local indent = r.kind == "item" and P(Spine.ROW.indent) or 0
            b:ClearAllPoints()
            Geometry.At(b, sp.parent, g.x + ins, g.y + r.y, g.w - 2 * ins, r.h)
            b.text:ClearAllPoints()
            b.text:SetPoint("LEFT", b, "LEFT", Geometry.Px(b, pad + indent), 0)
            local right = r.kind == "head" and (pad + P(Spine.ROW.chevron) + pad) or pad
            b.text:SetPoint("RIGHT", b, "RIGHT", -Geometry.Px(b, right), 0)
            b.placed = true
        end
    end
    -- A row on its way out gives the pointer to the one that takes its place.
    for _, b in pairs(sp.buttons) do
        b:EnableMouse(b.placed)
        if not b.placed then b.Point(false, true) end
        ns.Passage.Frame(b, b.placed)
    end
end

-- The shown rows' labels in the spine's font, and their colors. A label wider than its box is
-- cut with "..." by the client: the text is anchored on both sides and never wraps.
local function dressLabels(sp)
    local g = sp.geo
    if g then
        for _, b in pairs(sp.buttons) do
            if b.placed then
                Render.Font(b.text, g.font, g.textPx)
                if b.kind == "head" then
                    b.text:SetText(Spine.GroupLabel(b.id))
                else
                    b.text:SetText(sp.o.label and sp.o.label(b.id) or b.id)
                end
            end
        end
    end
    paintLabels(sp)
end

-- The rows again (a group opened or closed, the items or the geometry changed): buttons, the
-- static art and the marker. snap draws the marker at its target.
function Spine.Reflow(sp, snap)
    sp.reflows = (sp.reflows or 0) + 1
    local s = sp.geo and sp.geo.s or 1
    sp.rows = Spine.Rows(sp.items, sp.open, s)
    keepFocus(sp)
    placeButtons(sp)
    dressLabels(sp)
    Spine.DrawStatic(sp)
    Spine.Retarget(sp, snap)
end

-- A spine on parent. o: label(id) (a row's text), onSelect(id), onEscape() (Escape while
-- engaged), motionOn() (Daylight UI's motion setting by default).
function Spine.New(parent, o)
    local sp = { parent = parent, o = o or {}, buttons = {}, rows = {}, items = {} }
    -- Over the spine band (level + 1) and under the rows' labels (level + 3).
    local L = parent:GetFrameLevel()
    sp.staticView = Render.NewView(parent, { id = "static", level = L + 2 })
    sp.marker = CreateFrame("Frame", nil, parent)
    sp.marker:SetFrameLevel(L + 2)
    sp.markerView = Render.NewView(sp.marker, { id = "marker", level = L + 2 })
    sp.driver = CreateFrame("Frame", nil, parent)
    sp.step = function(_, elapsed) Spine.Step(sp, elapsed) end
    local k = CreateFrame("Frame", nil, parent)
    sp.keys = k
    k:EnableKeyboard(false)
    -- A key that is used does not pass on. The key is held back before it is used, and a key the
    -- game refuses to hold back is the game's alone: nothing here acts on it. A list closed by
    -- Escape sets the keyboard again once the key is up (Spine.PopupChanged), so its Escape never
    -- reaches the game menu.
    k:SetScript("OnKeyDown", function(self, key)
        if inCombat() then return end
        if sp.held then return propagate(self, true) end
        if not propagate(self, false) then return propagate(self, true) end
        sp.inKey = true
        local ok, used = ns.Daylight.Run(Spine.Key, sp, key)
        sp.inKey = nil
        -- Set again, since what the key ran may have set it (a window closing lets the keys go).
        propagate(self, not (ok and used))
    end)
    k:SetScript("OnKeyUp", function() Spine.ApplyKeys(sp) end)
    k:RegisterEvent("PLAYER_REGEN_DISABLED")
    k:RegisterEvent("PLAYER_REGEN_ENABLED")
    k:SetScript("OnEvent", function(self, event)
        if event == "PLAYER_REGEN_DISABLED" then
            -- The fight starts: every key goes to the game until it ends.
            propagate(self, true)
            self:EnableKeyboard(false)
        elseif event == "PLAYER_REGEN_ENABLED" then
            Spine.ApplyKeys(sp)
        elseif event == "GLOBAL_MOUSE_DOWN" then
            -- A click anywhere but the spine's rows lets the keys go.
            for _, b in pairs(sp.buttons) do
                if b:IsShown() and b:IsMouseOver() then return end
            end
            Spine.Release(sp)
        end
    end)
    parent:HookScript("OnHide", function()
        if ns.Controls and ns.Controls.Blur then ns.Controls.Blur() end
        Spine.Release(sp)
        sp.motion = nil
        sp.driver:SetScript("OnUpdate", nil)
        if sp.target then Spine.DrawMarker(sp, sp.target) end
    end)
    return sp
end

-- The list, the current module and the open group set together, then one reflow and one
-- retarget (a switch changed what is listed, the window opened). o.open names the group to
-- open. Without it the open group stays while it still shows a row and the current module is
-- the same; else the current module's group opens. A group the player closed stays closed.
-- o.snap draws the marker at its target, in the accent as it is now.
function Spine.Reconcile(sp, ids, current, o)
    o = o or {}
    sp.items = {}
    for i, id in ipairs(ids) do sp.items[i] = id end
    local was = sp.current
    sp.current = current
    if o.open ~= nil then
        sp.open = o.open
    elseif sp.open ~= nil then
        local still = false
        for _, g in ipairs(Spine.Shown(sp.items)) do
            if g.id == sp.open then still = true end
        end
        if not still or was ~= current then sp.open = current and Spine.GroupId(current) or nil end
    end
    if o.snap then sp.accent = Style.Accent() end
    if sp.geo then Spine.Reflow(sp, o.snap) end
end

-- The modules shown (ids, any order). Rows for ids no longer shown go away.
function Spine.SetItems(sp, ids)
    sp.items = {}
    for i, id in ipairs(ids) do sp.items[i] = id end
    if sp.geo then Spine.Reflow(sp) end
end

-- The current module: its group opens and the marker moves to its row.
function Spine.SetCurrent(sp, id)
    if sp.current == id and sp.open == Spine.GroupId(id) then return recover(sp) end
    sp.current = id
    sp.open = Spine.GroupId(id)
    if sp.geo then Spine.Reflow(sp) end
end

local function sameColor(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    return a[1] == b[1] and a[2] == b[2] and a[3] == b[3] and a[4] == b[4]
end

-- Lays the spine at geo { x, y, w, s, unit, font, textPx } (px on parent, y the rows' top, unit
-- the parent's UI units per physical px). A new scale, place, width or px size lays the rows
-- out again and draws the marker at its target. The same geometry keeps the rows and a glide:
-- only the labels' font and a changed accent are drawn again.
function Spine.Layout(sp, geo)
    local old = sp.geo
    local moved = not old or old.x ~= geo.x or old.y ~= geo.y or old.w ~= geo.w or old.s ~= geo.s
        or old.unit ~= geo.unit
    sp.geo = geo
    local accent = Style.Accent()
    if moved or not old then
        sp.accent = accent
        return Spine.Reflow(sp, true)
    end
    dressLabels(sp)
    if not sameColor(accent, sp.accent) then
        sp.accent = accent
        paintLabels(sp)
        Spine.DrawStatic(sp)
        if sp.drawn then Spine.DrawMarker(sp, sp.drawn) end
    end
    recover(sp)
end

-- A dropdown's list opened or closed: the keyboard follows (Escape closes an open list). Inside
-- a key's own handler it waits for the key to go up.
function Spine.PopupChanged(sp)
    if sp.inKey then return end
    Spine.ApplyKeys(sp)
end

-- The accordion and focus as they are, for Spine.Restore.
function Spine.State(sp)
    local f = sp.focus
    return { open = sp.open, focus = f and { kind = f.kind, id = f.id }, focusVisible = sp.focusVisible }
end

-- Puts back the open group and the focus from Spine.State. Keys and engagement stay as they are.
function Spine.Restore(sp, state)
    if not state then return end
    local f = state.focus
    sp.focus = f and { kind = f.kind, id = f.id } or nil
    sp.focusVisible = state.focusVisible and true or false
    sp.open = state.open
    if sp.geo then Spine.Reflow(sp) end
end

-- Draws the marker at its target now (the window opened).
function Spine.Snap(sp)
    sp.accent = Style.Accent()
    Spine.Retarget(sp, true)
end
