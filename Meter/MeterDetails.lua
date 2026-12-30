-- The meter's details window as a PinnoUI window: a click on a meter row opens the player's
-- spells, targets (attackers for damage taken) and death. Daylight UI works out every list
-- (Daylight.Meter.SpellList, TargetList, DeathList) and finds the player again as the list changes
-- (Who, Find). When the lists cannot be read, Daylight UI's own window opens.
--
-- It takes the look of the meter window that opened it (Details.Settings), or one of its own, and
-- keeps its own size, scale and place. Its settings page draws the same view on sample data
-- (Details.NewView, LayoutView, FillView).
--
-- Names and amounts may be secret in a fight. They go to bars and font strings only; shares
-- and sorting need every amount plain, else the game's order stays.

local _, ns = ...
if not ns.ready then return end

local Daylight, Panel, Layout, Style, Render, Geometry, Construct, Controls, Meter =
    ns.Daylight, ns.Panel, ns.Layout, ns.Style, ns.Render, ns.Geometry, ns.Construct, ns.Controls, ns.Meter

local Details = {}
ns.MeterDetails = Details

-- Px at local scale 1. Daylight UI's 640 x 440 window and 170 player list at 1.2 px per unit.
-- look: "meter" (the look of the meter window that opened it) or "own" (Details.LOOK).
Details.DEFAULTS = { w = 768, h = 528, side = 204, tabs = 24, footer = 40, gap = 8, title = 60, nameSize = 22,
    tabW = 84, look = "meter" }
Details.KEY = "meterDetails"
Details.MIN_W, Details.MIN_H = 520, 320
Details.REFILL = 0.5      -- seconds between refills while the meter redraws (Daylight UI's)
Details.MARK_PX = 2       -- the picked player's accent at its row's start
Details.LINE_PX = 2       -- the open tab's line
Details.BUTTON = { w = 120, h = 30 }

-- Columns, px at scale 1 (Daylight UI's widths at 1.2).
Details.COLS = {
    spells = { { id = "amount", label = "Amount", w = 77 }, { id = "rate", label = "Per second", w = 106 },
               { id = "share", label = "%", w = 48 }, { id = "extra", label = "Overkill", w = 77 } },
    targets = { { id = "amount", label = "Amount", w = 84 }, { id = "share", label = "%", w = 53 } },
    death = { { id = "amount", label = "Amount", w = 77 }, { id = "hp", label = "Health", w = 60 },
              { id = "extra", label = "", w = 115 }, { id = "time", label = "When", w = 60 } },
}
Details.NAMES = { spells = "Spell", targets = "Name", death = "What" }
Details.TABS = { "spells", "targets", "death" }

-- Modes whose second tab lists attackers; whose spells carry overkill.
local ATTACKERS = { taken = true, avoidable = true }
local OVERKILL = { damage = true, dps = true }

-- The options of a meter's rows a list of rows takes (Meter.SizesFor).
local ROW_OPTIONS = { "rowHeight", "rowGap", "textSize", "valueSize", "font", "numberFont", "outline", "shadow", "material", "support",
    "overall", "edge", "rowStyle", "trackTop", "trackHeight", "textCenter", "textInset", "wellColor", "wellAlpha",
    "fillAlpha", "fillOn", "overallInk", "textAlpha" }

local function newState()
    return { tab = 1, sort = { spells = { id = "amount", desc = true }, targets = { id = "amount", desc = true } },
        offset = 0, sideOffset = 0 }
end

local win            -- the live view, or nil
local state = newState()

local function isSecret(v)
    local f = rawget(_G, "issecretvalue")
    return f ~= nil and f(v) == true
end

local function plainNumber(v) return type(v) == "number" and not isSecret(v) end

-- == Settings ==

-- Earlier builds copied these from the first meter window that opened this one. No control ever
-- wrote them, so a store marked inherited holds copies alone and drops them once.
local COPIED = { "header", "pad", "rowHeight", "rowGap", "textSize", "font", "titleFont", "titleSize" }
function Details.DropCopies(s)
    if type(rawget(s, "inherited")) == "nil" then return end
    for _, k in ipairs(COPIED) do s[k] = nil end
    s.inherited = nil
end

-- The window's saved settings. While none can be made or read (before PinnoUI's settings
-- exist, or a secret store) it is a fresh copy of the defaults, marked spare. A write to it is
-- dropped, Set refuses it, and the shared defaults never change.
local spare = setmetatable({}, { __mode = "k" })
local function store()
    local s = Layout.Store(Details.KEY)
    if not s then
        s = Layout.Fill({}, Details.DEFAULTS)
        spare[s] = true
        return s
    end
    Details.DropCopies(s)
    return Layout.Fill(s, Details.DEFAULTS)
end

-- The size keys PinnoUI Settings presents (M14), each with its allowed range in px at scale 1.
-- The window's grip clamps width and height to the same bounds.
Details.SIZE_KEYS = { "w", "h", "side", "tabs", "tabW", "footer", "gap", "title", "nameSize" }
Details.RANGES = {
    w = { Details.MIN_W, 2400 }, h = { Details.MIN_H, 1600 }, side = { 100, 360 }, tabs = { 16, 48 },
    tabW = { 48, 160 }, footer = { 24, 80 }, gap = { 0, 24 }, title = { 40, 120 }, nameSize = { 12, 40 },
}

-- What a look of its own may set, stored only once set. The keys are the meter's, but for the
-- parts only this window has (HERE).
Details.LOOK = { "windowStyle", "font", "numberFont", "titleFont", "textSize", "valueSize", "outline", "shadow", "titleCase",
    "rowHeight", "rowGap", "material", "barColor", "barCustom", "barStops", "well.on", "well.color", "well.alpha",
    "fill.on", "fill.alpha", "rowText.alpha", "edge", "reach", "secondaryReach", "primaryV", "secondaryV",
    "cornerWeight", "cornerWeight2", "overall", "background", "support", "architecture",
    "headRule.on", "headRule.color", "headRule.alpha", "headRule.size",
    "spellBars", "text.color", "labels.color", "labels.alpha", "labels.size",
    "name.source", "name.color", "name.alpha", "accent.source", "accent.color", "accent.alpha" }
for _, k in ipairs(Meter.BODY_KEYS) do Details.LOOK[#Details.LOOK + 1] = k end
local LOOK = {}
for _, k in ipairs(Details.LOOK) do LOOK[k] = true end

-- What a look of a profile may carry (Profiles.lua), by its values: these keys have no default of their own.
Details.SETTINGS = { barStops = "stops", barColor = "list", spellBars = "list", shadow = "switch" }
for _, k in ipairs(Details.LOOK) do
    local word = k:match("%a+$") or ""
    if word == "color" or k == "barCustom" then Details.SETTINGS[k] = "color"
    elseif word == "source" or word == "material" or word == "outline" or word:find("[fF]ont$") then Details.SETTINGS[k] = "list" end
end

-- What a part takes from meter settings m when no meter setting is named like it. t is this
-- window's settings: a number's size follows a text size of its own, as the meter's does.
-- outline is the rows' text, labels.outline the text off the bars.
local HERE = {
    outline = function(m) return Meter.BarOutline(m) end,
    ["labels.outline"] = function(m, t) return rawget(t, "outline") or m.outline end,
    valueSize = function(m, t) return rawget(t, "textSize") or m.valueSize end,
    spellBars = function() return "spell" end,
    ["text.color"] = function() return Style.PANEL.text end,
    ["labels.color"] = function(m) return m["fight.color"] end,
    ["labels.alpha"] = function(m) return m["fight.alpha"] end,
    ["labels.size"] = function(m) return m.titleSize end,
    ["name.source"] = function() return "class" end,
    ["name.color"] = function(m) return m["title.color"] end,
    ["name.alpha"] = function(m) return m["title.alpha"] end,
    ["accent.source"] = function() return "class" end,
    ["accent.color"] = function() return Style.WINDOW_RAIL.graphite end,
    ["accent.alpha"] = function() return 1 end,
}

-- This window's settings beside meter settings m: its sizes, the look keys its own look holds,
-- and m's for all the rest, read when asked. A new table each time; reading makes no store.
function Details.Settings(m)
    local own, S = Layout.Peek(Details.KEY) or Details.DEFAULTS, {}
    for k, v in pairs(Details.DEFAULTS) do
        S[k] = own[k]
        if type(S[k]) == "nil" then S[k] = v end
    end
    if S.look == "own" then
        for _, k in ipairs(Details.LOOK) do
            local v = rawget(own, k)
            if not isSecret(v) then S[k] = v end
        end
    end
    S.header = S.title
    return setmetatable(S, { follows = LOOK, __index = function(t, k)
        local here = HERE[k]
        if here then return here(m, t) end
        return m[k]
    end })
end

-- A size's value: the saved one, else its default. Reading makes no store.
function Details.Size(key)
    local s = Layout.Peek(Details.KEY)
    local v = s and s[key]
    if v == nil then v = Details.DEFAULTS[key] end
    return v
end

-- Lays the window out again after a setting changed, while it shows.
local function relayout()
    if win and ns.Passage.Shown(win.p.frame) then Details.Layout() end
end

-- Sets one setting (the first write makes the store; nil gives a look key back to the meter) and
-- lays the open window out at once.
function Details.Set(key, value)
    local s = store()
    if spare[s] then return end
    s[key] = value
    relayout()
end

-- Draws the stored settings again.
function Details.Redraw() relayout() end

-- Notes what is saved, for an undo to drop a table its gesture made (Layout.Track), or to take back
-- what the first write to an older table changed: the copies it dropped, the defaults it filled in.
function Details.Track()
    local drop, s, was = Layout.Track(Details.KEY, Details.DEFAULTS), Layout.Peek(Details.KEY), {}
    if not s then return drop end
    for _, k in ipairs(COPIED) do was[k] = rawget(s, k) end
    was.inherited = rawget(s, "inherited")
    local unset = {}
    for k in pairs(Details.DEFAULTS) do
        if type(rawget(s, k)) == "nil" then unset[#unset + 1] = k end
    end
    return function()
        if Layout.Peek(Details.KEY) ~= s then return false end
        for k, v in pairs(was) do s[k] = v end
        for _, k in ipairs(unset) do s[k] = nil end
        return true
    end
end

-- Puts every size back to its default. Position and scale stay (the mover's own resets).
function Details.ResetSizes()
    local s = Layout.Peek(Details.KEY)
    if not s then return end
    Layout.Reset(s, Details.DEFAULTS, Details.SIZE_KEYS)
    relayout()
end

-- Gives every look key back to the meter. The window keeps its look choice.
function Details.ResetLook()
    local s = Layout.Peek(Details.KEY)
    if not s then return end
    for _, k in ipairs(Details.LOOK) do s[k] = nil end
    relayout()
end

-- The color of the open tab, the sorted column and the picked player's mark.
local function accentOf(S)
    if S["accent.source"] == "custom" then return S["accent.color"] end
    return Style.Accent()
end

-- text in the header's case (Header capitals), as Panel.SetTitle writes a meter's title.
local function cased(S, text)
    if S.titleCase == "upper" then return text:upper() end
    return text
end

-- What settings S draw with that no meter setting tells of: the class color and the font files
-- their font keys name now.
local function outsideOf(S)
    local c, file = Style.Accent(), ns.Media.FontFile
    return table.concat({ c[1], c[2], c[3], file(S.font), file(S.numberFont), file(S.titleFont) }, "|")
end

-- == Building ==

-- A view on parent: the window without its data, its place or its keys. o: name, noDrag, onMoved(p),
-- again() (a tab, a column or the wheel changed what shows), pick(rank), report(), close(), sample (a settings preview).
function Details.NewView(parent, o)
    local p = Panel.New({ name = o.name, parent = parent, title = "", preset = Construct.PANEL.preset, noDrag = o.noDrag,
        sample = o.sample, onMoved = o.onMoved })
    local v = { p = p, o = o, state = o.state or newState(), heads = {} }
    local st = v.state

    -- The header's text, tabs and close sit on their own frame above the window's layers.
    v.top = CreateFrame("Frame", nil, p.frame)
    v.top:SetFrameLevel(p.frame:GetFrameLevel() + 8)
    v.top:SetAllPoints(p.frame)
    v.name = Render.Text(v.top, "GameFontHighlightLarge", Style.PANEL.text)
    v.sub = Render.Text(v.top, "GameFontHighlightSmall", Style.PANEL.dim)
    v.players = Render.Text(p.content, "GameFontHighlightSmall", Style.PANEL.dim)
    for _, fs in ipairs({ v.name, v.sub, v.players }) do
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
    end
    v.closeCtl = Controls.Close(v.top, { run = o.close })
    v.closeCtl.frame:SetFrameLevel(v.top:GetFrameLevel() + 4)

    -- The player list on the left, the tab's table on the right, both wheel-scrolled.
    v.side = Panel.List(p.content)
    v.table = Panel.List(p.content)
    v.marks = Render.NewView(v.side.content, { id = "marks", level = v.side.content:GetFrameLevel() + 5 })
    for _, l in ipairs({ v.side, v.table }) do
        l.content:EnableMouseWheel(true)
        l.content:SetScript("OnMouseWheel", function(_, d)
            local key = l == v.side and "sideOffset" or "offset"
            st[key] = math.max(0, st[key] - d)
            o.again()
        end)
    end
    v.empty = Render.Text(v.table.content, "GameFontHighlightSmall", Style.PANEL.dim)
    v.empty:SetJustifyH("CENTER")

    v.report = Controls.Button(p.content, { label = "Report", kind = "primary", run = o.report })
    v.close = Controls.Button(p.content, { label = "Close", run = o.close })
    return v
end

local function build()
    win = Details.NewView(nil, { name = "PinnoUIMeterDetails", state = state,
        onMoved = function() Daylight.Mover.Save(Layout.MoverKey(Details.KEY)) end,
        again = function(tab) if tab then Details.Layout() else Details.Refill(true) end end,
        pick = function(rank)
            state.who = Daylight.Meter.Who(state.inst.id, rank)
            Details.Refill(true)
        end,
        report = function()
            local rank = state.inst and state.who and Daylight.Meter.Find(state.inst.id, state.who)
            if rank then Daylight.Meter.Report(state.inst.id, win.p.frame, rank) end
        end,
        close = function() Details.Close() end })
    local p = win.p
    p.frame:SetFrameStrata("DIALOG")
    p.frame:SetToplevel(true)
    p.frame:Hide()
    Panel.RaiseOnClick(p)

    -- Escape closes it, as it closes Daylight UI's own windows.
    win.esc = Daylight.EscapeFor(function() Details.Close() end)

    Layout.Mover(p.frame, Details.KEY, "PinnoUI meter details", { x = 0, y = 80 })
    Layout.WhileShown(p.frame, Details.KEY, function() if win and ns.Passage.Shown(p.frame) then Details.Layout() end end)
    win.grip = Layout.Grip(p.frame, {
        mover = Details.KEY,
        bounds = function()
            return Details.RANGES.w[1], Details.RANGES.h[1], Details.RANGES.w[2], Details.RANGES.h[2]
        end,
        onResize = function(w, h)
            local s = store()
            s.w, s.h = w, h
            Details.Layout()
        end,
    })
end

local function tabLabels(v, info)
    local out = { "Spells", info and ATTACKERS[info.mode] and "Attackers" or "Targets", "Death" }
    for i, text in ipairs(out) do out[i] = cased(v.S, text) end
    return out
end

-- == Layout ==

-- The columns of the open tab, in drawn px.
local function colsOf(v)
    local out = {}
    for i, c in ipairs(Details.COLS[Details.TABS[v.state.tab]]) do
        out[i] = { id = c.id, label = c.label, w = Layout.Px(c.w, v.s), justify = "RIGHT" }
    end
    return out
end

-- Colors column header b: the sorted column in the accent (a class color lifted to read on the dark
-- body), the one under the pointer in the text color, the rest as labels.
local function inkHead(v, b)
    local S, sort = v.S, v.state.sort[Details.TABS[v.state.tab]]
    if sort and sort.id == b.col then
        Render.TextColor(b.text, S["accent.source"] == "custom" and S["accent.color"] or Style.AccentInk(), S["accent.alpha"])
    elseif sort and b.over then Render.TextColor(b.text, S["text.color"])
    else Render.TextColor(b.text, S["labels.color"], S["labels.alpha"]) end
end

-- A column header: a button per column (sorting where the tab sorts), the name column first.
local function headButton(v, i)
    local b = v.heads[i]
    if b then return b end
    b = CreateFrame("Button", nil, v.p.content)
    b.text = Render.Text(b, "GameFontHighlightSmall", Style.PANEL.dim)
    b.text:SetAllPoints()
    b.text:SetWordWrap(false)
    b:SetScript("OnClick", function()
        local sort = v.state.sort[Details.TABS[v.state.tab]]
        if not (sort and b.col) then return end
        if sort.id == b.col then sort.desc = not sort.desc else sort.id, sort.desc = b.col, b.col ~= "name" end
        v.o.again()
    end)
    b:SetScript("OnEnter", function() b.over = true; inkHead(v, b) end)
    b:SetScript("OnLeave", function() b.over = false; inkHead(v, b) end)
    v.heads[i] = b
    return b
end

-- The tab strip on the header's line, its right end at x px.
local function layoutTabs(v, x, bottom)
    local S, s = v.S, v.s
    local w, h = 3 * Layout.Px(S.tabW, s), Layout.Px(S.tabs, s)
    local to = { style = "rail", x = x - w, y = bottom - h, w = w, thick = h, font = S.titleFont,
        textPx = math.max(4, Layout.Px(S["labels.size"], s)), textColor = S["text.color"], dimColor = S["labels.color"], dimAlpha = S["labels.alpha"],
        colors = { underline = accentOf(S) }, underline = { size = Details.LINE_PX, alpha = S["accent.alpha"] } }
    if v.tabs then
        for k, val in pairs(to) do v.tabs.o[k] = val end
        v.tabs.active = v.state.tab
        Panel.LayoutTabs(v.tabs)
    else
        to.labels, to.active = tabLabels(v), v.state.tab
        to.onSelect = function(i)
            v.state.tab, v.state.offset = i, 0
            v.o.again(true)
        end
        v.tabs = Panel.Tabs(v.top, to)
    end
    return x - w
end

-- Lays view v out for settings S (Details.Settings) at local scale s.
function Details.LayoutView(v, S, s)
    v.S, v.s = S, s
    local p, f = v.p, v.p.frame
    local function px(n) return Layout.Px(n, s) end
    local o = Meter.SizesFor(S, s)
    o.closeSize = v.closeCtl:GlyphPx(s)
    local g = Panel.BodyFrame(S, s, Meter.DEFAULTS)
    local band = Panel.DrawBody(p, S, s, o, g)
    o = p.o
    local W, H, pad, gap = o.w, o.h, o.pad, px(S.gap)
    local label = math.max(4, px(S["labels.size"]))
    local text, line = Panel.TextStyle({ outline = S["labels.outline"], shadow = o.shadow }), label + 4
    local cw = W - 2 * pad
    local footer, side = px(S.footer), px(S.side)
    local function labelled(fs, font)
        Render.Font(fs, font, label, text)
        Render.TextColor(fs, S["labels.color"], S["labels.alpha"])
    end

    -- Header: the player large, mode and fight under them; the tabs at the right, then the close
    -- button.
    local nameH = px(S.nameSize) + 4
    local ny = math.floor((band.h - nameH - line) / 2 + 0.5)
    local area = v.closeCtl:Layout(f, band.h, pad, s)
    local room = math.max(1, layoutTabs(v, W - v.closeCtl.rect.right - area - pad, band.h) - 2 * pad - 2)
    Render.Font(v.name, S.titleFont, px(S.nameSize), text)
    v.name:ClearAllPoints()
    Geometry.At(v.name, f, pad + 2, ny, room, nameH)
    v.nameFoot, v.nameRoom = ny + nameH, room
    labelled(v.sub, S.font)
    v.sub:ClearAllPoints()
    Geometry.At(v.sub, f, pad + 2, ny + nameH, room, line)

    -- Body (content px): "Players" over the list, column headers over the table.
    local listY = line + math.floor(gap / 2)
    local bodyH = math.max(1, (H - Panel.Top(p) - pad) - listY - footer - gap)
    local rows = { iconGap = px(2), colGap = px(8) }
    for _, k in ipairs(ROW_OPTIONS) do rows[k] = o[k] end
    Panel.PlaceList(v.side, 0, listY, side, bodyH, rows)
    local tx, tw = side + gap, cw - side - gap
    Panel.PlaceList(v.table, tx, listY, tw, bodyH, rows)
    local inset = Panel.RowInset(v.table)
    labelled(v.players, S.titleFont)
    v.players:SetText(cased(S, "Players"))
    v.players:ClearAllPoints()
    Geometry.At(v.players, p.content, inset, 0, side, line)

    -- Column headers over the table, at the table's own column spans.
    local tab, cs = Details.TABS[v.state.tab], colsOf(v)
    local spans, nameEnd = Panel.CellSpans(v.table, cs)
    local lead = tab ~= "targets" and o.rowHeight + px(2) or 0
    local heads = { { id = "name", label = Details.NAMES[tab], x = lead + inset, w = nameEnd - lead, justify = "LEFT" } }
    for i, c in ipairs(cs) do heads[i + 1] = { id = c.id, label = c.label, x = spans[i].x, w = spans[i].w, justify = "RIGHT" } end
    for i, h in ipairs(heads) do
        local b = headButton(v, i)
        b.col = h.id
        b:ClearAllPoints()
        Geometry.At(b, p.content, tx + h.x, 0, math.max(1, h.w), line)
        Render.Font(b.text, S.titleFont, label, text)
        b.text:SetJustifyH(h.justify)
        b.text:SetText(cased(S, h.label))
        b:Show()
    end
    for i = #heads + 1, #v.heads do v.heads[i]:Hide() end
    v.headCount = #heads

    v.empty:ClearAllPoints()
    Geometry.At(v.empty, v.table.content, px(12), px(24), math.max(1, tw - px(24)), o.textSize + 4)
    Render.Font(v.empty, S.font, o.textSize, text)
    Render.TextColor(v.empty, S["labels.color"], S["labels.alpha"])

    -- Footer: Report and Close at the right.
    local bw, bh = px(Details.BUTTON.w), math.min(footer, px(Details.BUTTON.h))
    local by = H - Panel.Top(p) - pad - bh
    v.report.font, v.close.font = S.font, S.font
    v.close:Layout(cw - bw, by, bw, s, bh)
    v.report:Layout(cw - 2 * bw - gap, by, bw, s, bh)

    -- Overall takes every layer. The shell and rows take it through their options; the header's
    -- frame, the body's texts and the buttons take it as their alpha.
    for _, r in ipairs({ v.top, v.players, v.empty, v.report.frame, v.close.frame }) do r:SetAlpha(o.overall) end
    for _, b in ipairs(v.heads) do b:SetAlpha(o.overall) end
end

-- The live window, laid out and filled.
function Details.Layout()
    if not (win and state.inst) then return end
    local S, s = Details.Settings(state.inst.store), Layout.Scale(win.p.frame)
    state.outside = outsideOf(S)
    Details.LayoutView(win, S, s)
    win.grip.Place()
    Details.Refill(true)
end

-- == Filling ==
--
-- A view fills from a source D: { id (the meter window's), st (its settings), rows(), spells(rank),
-- targets(rank), death(rank) }, each list or nil and why, as Daylight.Meter gives them.

-- Shares (whole percent of the total) and whether every amount is plain.
local function plainShares(entries)
    local total = 0
    for _, e in ipairs(entries) do
        if not plainNumber(e.d.amount) then return false end
        total = total + e.d.amount
    end
    for _, e in ipairs(entries) do e.share = total > 0 and math.floor(100 * e.d.amount / total + 0.5) or nil end
    return true
end

-- What spell d shows in the last column in mode: "Deadly", "Avoidable" or "Overkill" (its amount), or nil.
local function extraOf(d, mode)
    if ATTACKERS[mode] then
        if not isSecret(d.deadly) and d.deadly == true then return "Deadly" end
        if not isSecret(d.avoidable) and d.avoidable == true then return "Avoidable" end
    elseif OVERKILL[mode] and type(d.overkill) ~= "nil" then return "Overkill" end
end
local EXTRA_RANK = { Deadly = 2, Avoidable = 1 }

-- Sorts entries by the tab's column as it shows in mode; a list with a secret amount keeps the game's order.
local function sortEntries(entries, sort, plain, mode)
    if not (plain and sort) then return end
    local key = sort.id
    local function val(e)
        if key == "name" then return type(e.d.name) == "string" and not isSecret(e.d.name) and e.d.name or "" end
        if key == "rate" then return plainNumber(e.d.rate) and e.d.rate or 0 end
        if key == "extra" then
            local extra = extraOf(e.d, mode)
            return EXTRA_RANK[extra] or extra == "Overkill" and plainNumber(e.d.overkill) and e.d.overkill or 0
        end
        return e.d.amount
    end
    table.sort(entries, function(a, b)
        local x, y = val(a), val(b)
        if sort.desc then return x > y end
        return x < y
    end)
end

-- Column k of table row r: text in the row text's color, or c for a word with a meaning of its own,
-- at the row text's alpha (Panel.RowTextAlpha).
local function setCell(v, r, k, text, c)
    local fs = r.cells[k]
    if type(text) == "nil" then text = "" end
    fs:SetText(text)
    Render.TextColor(fs, c or v.S["text.color"], Panel.RowTextAlpha(v.table))
end

-- One of Daylight UI's inks over a bar of any color: eased toward the row text's color, so a red amount
-- reads on a green bar.
Details.INK_EASE = 0.55
local function wordInk(v, c) return Style.Mix(c, v.S["text.color"], Details.INK_EASE) end

local function spellTip(bar)
    local tip = rawget(_G, "GameTooltip")
    local id = bar.spellId
    if not tip or not plainNumber(id) then return end
    tip:SetOwner(bar, "ANCHOR_RIGHT")
    tip:SetHyperlink("spell:" .. id)
    tip:Show()
end

local function spellTipOff(bar)
    local tip = rawget(_G, "GameTooltip")
    if tip and tip:GetOwner() == bar then tip:Hide() end
end

-- Row i of the table, wired for the spell tooltip once.
local function tableRow(v, i)
    local r = Panel.Row(v.table, i)
    if not r.wired then
        r.wired = true
        r.bar:EnableMouse(true)
        r.bar:SetScript("OnEnter", spellTip)
        r.bar:SetScript("OnLeave", spellTipOff)
    end
    return r
end

local function fillSpells(v, D, rank, info)
    local list, colors = D.spells(rank)
    if not list then return nil, colors end
    local entries = {}
    for i, d in ipairs(list) do entries[i] = { d = d, color = type(colors) == "table" and colors[i] or nil } end
    local plain = plainShares(entries)
    sortEntries(entries, v.state.sort.spells, plain, info.mode)
    local top = 1
    if entries[1] then top = entries[1].d.amount end
    if plain then
        for _, e in ipairs(entries) do if e.d.amount > top then top = e.d.amount end end
    end
    local bar, stops = Meter.RowColors(v.S, info.class)
    local each = v.S.spellBars == "spell"
    local cs = colsOf(v)
    local fit = Panel.ListFits(v.table)
    v.state.offset = math.max(0, math.min(v.state.offset, #entries - fit))
    local n = 0
    for i = v.state.offset + 1, math.min(#entries, v.state.offset + fit) do
        n = n + 1
        local e, d = entries[i], entries[i].d
        local r = tableRow(v, n)
        Panel.RowIcon(v.table, n, true, d.icon)
        Panel.RowCells(v.table, n, cs)
        local c = each and e.color or nil
        Panel.SetRow(v.table, n, d.amount, top, nil, nil, c or bar, not c and stops or nil, v.S["text.color"])
        r.name:SetText(d.name)
        r.bar.spellId = d.id
        setCell(v, r, 1, Meter.Number(D.st, d.amount))
        setCell(v, r, 2, Meter.Number(D.st, d.rate))
        setCell(v, r, 3, e.share and (e.share .. "%") or "")
        local extra = extraOf(d, info.mode)
        if extra == "Overkill" then setCell(v, r, 4, Meter.Number(D.st, d.overkill))
        elseif extra then setCell(v, r, 4, Daylight.Text(extra), wordInk(v, Style.Ink(extra == "Deadly" and "BAD" or "WARN")))
        else setCell(v, r, 4, "") end
    end
    return n
end

local function fillTargets(v, D, rank, info)
    local list, why = D.targets(rank)
    if not list then return nil, why end
    local entries = {}
    for i, d in ipairs(list) do entries[i] = { d = d } end
    local plain = plainShares(entries)
    sortEntries(entries, v.state.sort.targets, plain)
    local top = 1
    if plain then for _, e in ipairs(entries) do if e.d.amount > top then top = e.d.amount end end
    elseif entries[1] then top = entries[1].d.amount end
    local cs = colsOf(v)
    local fit = Panel.ListFits(v.table)
    v.state.offset = math.max(0, math.min(v.state.offset, #entries - fit))
    local n = 0
    for i = v.state.offset + 1, math.min(#entries, v.state.offset + fit) do
        n = n + 1
        local e, d = entries[i], entries[i].d
        local r = tableRow(v, n)
        Panel.RowIcon(v.table, n, false)
        Panel.RowCells(v.table, n, cs)
        local hasClass = type(d.class) == "string" and d.class ~= ""
        local c, stops = Meter.RowColors(v.S, hasClass and d.class or info.class)
        Panel.SetRow(v.table, n, d.amount, top, nil, nil, c, stops, hasClass and Style.ClassTextColor(d.class) or v.S["text.color"])
        r.name:SetText(d.name)
        r.bar.spellId = nil
        setCell(v, r, 1, Meter.Number(D.st, d.amount))
        setCell(v, r, 2, e.share and (e.share .. "%") or "")
    end
    return n
end

local function fillDeath(v, D, rank, info)
    local list, why = D.death(rank)
    if not list then return nil, why or Daylight.Text("No death in this fight.") end
    local cs = colsOf(v)
    local fit = Panel.ListFits(v.table)
    v.state.offset = math.max(0, math.min(v.state.offset, #list - fit))
    local n = 0
    for i = v.state.offset + 1, math.min(#list, v.state.offset + fit) do
        n = n + 1
        local d = list[i]
        local r = tableRow(v, n)
        Panel.RowIcon(v.table, n, true, d.icon)
        Panel.RowCells(v.table, n, cs)
        -- The bar is the health left after the hit: Style.GOOD over half, Daylight UI's WARN to a
        -- quarter, BAD under.
        local hp = plainNumber(d.hp) and d.hp or 0
        local ink = hp <= 0.25 and Style.Ink("BAD") or hp <= 0.5 and Style.Ink("WARN") or Style.GOOD
        Panel.SetRow(v.table, n, hp, 1, nil, nil, ink, nil, v.S["text.color"])
        if type(d.source) == "string" then r.name:SetFormattedText("%s  ·  %s", d.spell or "", d.source)
        else r.name:SetText(d.spell or "") end
        r.bar.spellId = d.id
        if d.heal then setCell(v, r, 1, "+" .. Meter.Number(D.st, d.amount), wordInk(v, Style.GOOD))
        else setCell(v, r, 1, "-" .. Meter.Number(D.st, d.amount), wordInk(v, Style.Ink("BAD"))) end
        setCell(v, r, 2, plainNumber(d.hp) and (math.floor(d.hp * 100 + 0.5) .. "%") or "")
        if d.killing then
            local text = d.overkill and string.format(Daylight.Text("Overkill %s"), Meter.Number(D.st, d.overkill)) or Daylight.Text("Killing blow")
            setCell(v, r, 3, text, wordInk(v, Style.Ink("BAD")))
        else setCell(v, r, 3, "") end
        setCell(v, r, 4, string.format("-%.1fs", plainNumber(d.ago) and d.ago or 0))
    end
    return n
end

-- The player list: the meter window's rows (public MeterRows), the picked one marked.
local function fillSide(v, D, rank)
    local rows = D.rows()
    local fit = Panel.ListFits(v.side)
    v.state.sideOffset = math.max(0, math.min(v.state.sideOffset, #rows - fit))
    local top = rows[1] and rows[1].amount
    local n, mark = 0, nil
    for i = v.state.sideOffset + 1, math.min(#rows, v.state.sideOffset + fit) do
        n = n + 1
        local row = rows[i]
        local r = Panel.Row(v.side, n)
        local c, stops, tc, vc = Meter.RowColors(v.S, row.class, D.id)
        Panel.SetRow(v.side, n, row.amount, top, nil, nil, c, stops, tc or v.S["text.color"], vc or v.S["text.color"])
        Meter.NameText(r.name, D.st, row.rank or i, row.name)
        r.value:SetText(Meter.Number(D.st, row.amount))
        r.rank = row.rank or i
        if r.rank == rank then mark = n end
        if not r.wired then
            r.wired = true
            r.bar:EnableMouse(true)
            r.bar:SetScript("OnMouseUp", function(self, button)
                if button == "LeftButton" and self.rank then v.o.pick(self.rank) end
            end)
        end
        r.bar.rank = r.rank
    end
    Panel.HideRowsFrom(v.side, n)
    local o = v.side.o
    local list = Style.PanelContext(nil, accentOf(v.S))
    if mark then
        list[#list + 1] = { key = "pick", host = "marks", role = "accent", layer = "OVERLAY", sub = 1, x = 0,
            y = (mark - 1) * (o.rowHeight + o.rowGap), w = Details.MARK_PX, h = o.rowHeight,
            alpha = v.S["accent.alpha"] * o.overall, tint = { a = "accent" } }
    end
    Render.Execute(v.marks, list)
end

local FILL = { spells = fillSpells, targets = fillTargets, death = fillDeath }

-- Fills view v from source D: the player at rank (nil once they left the list) and info about them
-- (Daylight.Meter.SourceInfo).
function Details.FillView(v, D, rank, info)
    local S = v.S

    -- Header: the player; the mode and fight under them.
    local name = info.name
    if type(name) == "nil" then name = "" end
    v.name:SetText(name)
    Panel.TitleTag(v.p, v.name, v.s, S["name.source"] == "custom" and S["name.color"] or Style.ClassTextColor(info.class), S["name.alpha"],
        v.nameRoom, v.p.o.pad + 2, v.nameFoot)
    local fight = info.fight
    if type(fight) == "nil" then fight = "" end
    v.sub:SetFormattedText("%s  ·  %s", Meter.ModeName(info.mode), fight)
    local labels = tabLabels(v, info)
    for i, b in ipairs(v.tabs.buttons) do b.text:SetText(labels[i]) end
    for i = 1, v.headCount or 0 do inkHead(v, v.heads[i]) end

    fillSide(v, D, rank)
    local n, why
    if rank then n, why = FILL[Details.TABS[v.state.tab]](v, D, rank, info) end
    n = n or 0
    Panel.HideRowsFrom(v.table, n)
    v.empty:SetShown(n == 0)
    if n == 0 then v.empty:SetText(why or Daylight.Text("Nothing here for this player yet.")) end
    v.report:Refresh()
    v.close:Refresh()
end

-- The live window's source.
local live = {
    rows = function() return Daylight.Meter.Rows(state.inst.id) or {} end,
    spells = function(rank) return Daylight.Meter.SpellList(state.inst.id, rank) end,
    targets = function(rank) return Daylight.Meter.TargetList(state.inst.id, rank) end,
    death = function(rank) return Daylight.Meter.DeathList(state.inst.id, rank) end,
}

-- Reads every list again and draws it. Meter redraws call this; it runs at most every
-- REFILL seconds unless forced, with one more scheduled so the last change shows.
function Details.Refill(force)
    if not (win and ns.Passage.Shown(win.p.frame) and state.inst and state.who) then return end
    local now = GetTime()
    if not force and state.last and now - state.last < Details.REFILL then
        if not state.later then
            state.later = true
            C_Timer.After(Details.REFILL - (now - state.last), function()
                state.later = false
                Details.Refill()
            end)
        end
        return
    end
    state.last = now
    live.id, live.st = state.inst.id, state.inst.store
    state.rank = Daylight.Meter.Find(live.id, state.who)
    state.info = state.rank and Daylight.Meter.SourceInfo(live.id, state.rank) or state.info
    Details.FillView(win, live, state.rank, state.info or {})
end

-- == Open and close ==

-- Opens the details of the player at rank in meter window inst, as a click on their row does.
-- Daylight UI's own window opens when the lists cannot be read. row: what was clicked.
function Details.Open(inst, rank, row)
    if not Daylight.Meter.HoverReadable(inst.id) then
        Details.via = "daylight"
        Details.Close()
        return Daylight.Meter.Breakdown(inst.id, rank)
    end
    local who = Daylight.Meter.Who(inst.id, rank)
    if not who then return false end
    if not win then build() end
    store()
    state.inst, state.who, state.offset, state.sideOffset = inst, who, 0, 0
    state.info = Daylight.Meter.SourceInfo(inst.id, rank)
    -- Deaths mode opens on the Death tab, others leave it.
    if state.info and state.info.mode == "deaths" then state.tab = 3 elseif state.tab == 3 then state.tab = 1 end
    Details.via = "pinno"
    local f = win.p.frame
    if not ns.Passage.Shown(f) then ns.Moves.From(f, row) end
    ns.Moves.Frame(f, true, Details.Layout)
    Daylight.EscapeShown(win.esc, true)
    Panel.Raise(win.p)
    return true
end

function Details.Close()
    if not win then return end
    Daylight.EscapeShown(win.esc, false)
    ns.Moves.Frame(win.p.frame, false)
    state.inst, state.who = nil, nil
end

-- A meter window has new numbers, or was laid out again (laid), as each of its settings does: the
-- details that follow it do the same.
function Details.Changed(inst, laid)
    if state.inst ~= inst then return end
    if laid or outsideOf(win.S) ~= state.outside then relayout() else Details.Refill() end
end

-- A meter window went away: close when the details follow it.
function Details.MeterGone(id)
    if state.inst and state.inst.id == id then Details.Close() end
end

function Details.IsOpen() return win ~= nil and ns.Passage.Shown(win.p.frame) end
function Details.Window() return win end
function Details.State() return state end
