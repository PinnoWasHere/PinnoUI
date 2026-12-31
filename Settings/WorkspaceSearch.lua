-- Find a setting (Study 059-J's header field and searchRows; docs/tasks/p3-settings-search.yaml): the
-- field in the settings window's title bar, the index of every page's rows, the results in the
-- center, and the mark on the row a pick opens.
--
-- The index calls each page's own rows() while Controls.Describe gives descriptions in place of
-- controls, so a page needs no list of its own and is not built. Reading starts when the field takes
-- the keyboard, a few ms a frame, and the index is kept for the session. Searching saves nothing.

local _, ns = ...
if not ns.ready then return end

local Construct, Render, Style, Layout, Geometry, Controls, Daylight, Shell, Spine = ns.Construct, ns.Render, ns.Style,
    ns.Layout, ns.Geometry, ns.Controls, ns.Daylight, ns.Shell, ns.WorkspaceSpine

local Search = {}
ns.WorkspaceSearch = Search

local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min
local find = string.find

Search.BUDGET = 3        -- ms of reading a frame, or SHARE of a longer one; one Daylight UI row read can pass it
Search.SHARE = 0.2
Search.AGAIN = 0.15      -- s between two looks for results while something is read

-- == Words ==

-- Words a player may type for one another. A typed word of three letters or more stands for the
-- whole line it starts a word of; a shorter one only when it is that word.
Search.ALIKE = {
    { "opacity", "transparency", "transparent", "alpha" },
    { "size", "scale" },
    { "border", "outline", "edge", "rim" },
    { "bloom", "glow", "halo" },
    { "background", "backdrop", "well" },
    { "spacing", "gap", "padding", "margin" },
    { "angle", "bevel", "cut", "corner" },
    { "position", "offset", "anchor", "move" },
    { "health", "hp" },
    { "power", "mana", "energy", "rage" },
    { "experience", "xp" },
    { "nameplate", "plate" },
    { "font", "typeface" },
    { "bag", "inventory" },
}

-- text as it is matched: lower case, each run of signs and spaces one space, one at each end.
local function plain(text)
    return " " .. text:lower():gsub("[%p%s]+", " ") .. " "
end

local function alikeOf(word)
    for _, line in ipairs(Search.ALIKE) do
        for _, w in ipairs(line) do
            if w == word or #word >= 3 and w:sub(1, #word) == word then
                local out = {}
                for i, x in ipairs(line) do out[i] = " " .. x end
                return out
            end
        end
    end
end

-- The words of a typed text, or nil for none; color may be typed the British way. Each is { start (its match at a word's start), any, alike }.
local function wordsOf(text)
    local out = {}
    for word in plain(text):gsub("colou", "colo"):gmatch("%S+") do
        out[#out + 1] = { start = " " .. word, any = word, alike = alikeOf(word), places = {} }
    end
    return out[1] and out or nil
end

local function starts(low, w)
    if find(low, w.start, 1, true) then return true end
    if w.alike then
        for _, x in ipairs(w.alike) do
            if find(low, x, 1, true) then return true end
        end
    end
    return false
end

-- How well word w fits row, 1 best: it starts a word of the label, is in it or like one of its
-- words, is in where the row sits, or in its tooltip or o.words (told: those kept are current). Nil when
-- nowhere.
local function fit(row, w, told)
    local low = row.low
    if find(low, w.start, 1, true) then return 1 end
    if find(low, w.any, 1, true) or w.alike and starts(low, w) then return 2 end
    local at = w.places[row.place]
    if at == nil then
        at = starts(row.place.low, w)
        w.places[row.place] = at
    end
    if at then return 3 end
    if told and row.desc and starts(row.desc, w) then return 4 end
end

-- == Index ==
--
-- index.rows: { place, label, low, desc, r, c, off }, in the spine's order (the task file's design).
-- place: { id, tab, page, section, card, words, low }, tab and section nil for a page's own switch. words:
-- the tab's other names, found and never shown.
--
-- What may change is read again by index:Again(). index.live: { row, o } of each row that can be hidden
-- or renamed and { place, title } of each card title that can change. index.tips: { row, o } of each
-- tooltip that can. index.asked counts the times it was asked. A row or place in live holds in seen the
-- count its answer is of, a row in tips in told; an answer of an earlier count is never used.

local Index = {}
Index.__index = Index

-- group(id) gives the name of the group a module sits in.
function Search.NewIndex(group)
    return setmetatable({ rows = {}, live = {}, tips = {}, jobs = {}, read = {}, unread = 0, asked = 0, settled = 0,
        group = group }, Index)
end

local function textOf(v)
    if type(v) == "function" then v = v() end
    return type(v) == "string" and v or nil
end

-- Each of these reads one answer now, n the count it is of (index.asked).

local function readPlace(p, title, n)
    title = textOf(title)
    p.card = title and (Controls.SplitTitle(title)) or nil
    p.low = plain(table.concat({ p.group, p.page, p.section or "", p.card or "", p.words or "" }, " "))
    p.seen = n
end

local function readRow(row, o, n)
    local label = textOf(o.label) or ""
    row.label = Controls.SplitUnit(label)
    row.low = plain(label)
    row.off = o.hidden and o.hidden() and true or nil
    row.seen = n
end

local function readTip(row, o, n)
    row.desc = plain((Controls.TipText(o) or "") .. " " .. (o.words or ""))
    row.told = n
end

function Index:Add(place, d, r, c, n)
    local o = d.o
    local row = { place = place, r = r, c = c }
    readRow(row, o, n)
    if row.label == "" then return end
    readTip(row, o, n)
    self.rows[#self.rows + 1] = row
    if o.hidden or type(o.label) == "function" then
        row.live = o
        self.live[#self.live + 1] = { row = row, o = o }
    end
    if type(o.desc) == "function" or o.disabled and (o.desc or o.reason) then
        row.tips = true
        self.tips[#self.tips + 1] = { row = row, o = o }
    end
end

-- Whether what row is called, where it sits or whether it shows is still to be read again.
function Index:Old(row)
    return row.live and row.seen ~= self.asked or row.place.live and row.place.seen ~= self.asked
end

-- Reads row again on its own: whether it shows now.
function Index:Shows(row)
    if row.live and not Daylight.Run(readRow, row, row.live, self.asked) then return false end
    return not row.off
end

-- One tab's rows, or with no tab the page's own switch. Runs in a job.
function Index:Page(m, t)
    local tab, n = m.tabs[t], self.asked
    local function place(title)
        local p = { id = m.id, tab = t, page = m.label, group = self.group(m.id), section = tab and tab.label, words = tab and tab.words }
        readPlace(p, title, n)
        if type(title) == "function" then
            p.live = true
            self.live[#self.live + 1] = { place = p, title = title }
        end
        return p
    end
    if not tab then return self:Add(place(), m.switch({}), nil, nil, n) end
    local at
    for r, row in ipairs(tab.rows({})) do
        if row.section then
            at = place(row.section.o.title)
        elseif row.controls then
            at = at or place()
            for c, d in ipairs(row.controls) do
                if d then
                    self:Add(at, d, r, c, n)
                    self.each()
                end
            end
        end
    end
end

-- Asks for the pages of modules not read yet.
function Index:Want(modules)
    for _, m in ipairs(modules) do
        if not self.read[m.id] then
            self.read[m.id] = true
            for t = m.switch and 0 or 1, #m.tabs do
                self.unread = self.unread + 1
                self.jobs[#self.jobs + 1] = { run = function() self:Page(m, m.tabs[t] and t) end, page = true }
            end
        end
    end
end

-- Asks for everything that may have changed: which rows show and their names first, then the
-- tooltips. Until read, an answer kept from before counts as old. One that raises is reported and stays
-- old. True when that takes rows out of what Find gives.
function Index:Again()
    self.asked = self.asked + 1
    if self.again then return self.unread > 0 end
    self.again = true
    self.jobs[#self.jobs + 1] = { run = function()
        self.again = nil
        local n = self.asked
        for _, l in ipairs(self.live) do
            if l.place then
                Daylight.Run(readPlace, l.place, l.title, n)
            else
                Daylight.Run(readRow, l.row, l.o, n)

                -- In the same pass Daylight UI's row, slow to read, is read once for both.
                if l.row.tips then Daylight.Run(readTip, l.row, l.o, n) end
            end
            self.each()
            if self.asked ~= n then return end
        end
        self.settled = n
        for _, l in ipairs(self.tips) do
            if l.row.told ~= n then
                Daylight.Run(readTip, l.row, l.o, n)
                self.each()
                if self.asked ~= n then return end
            end
        end
    end }
    return true
end

function Index:Busy() return self.jobs[1] ~= nil end

-- Whether some page was asked for.
function Index:Begun() return next(self.read) ~= nil end

-- Whether every page is read and no row is old. Tooltips may still be.
function Index:Settled() return self.unread == 0 and self.settled == self.asked end

-- Does its jobs for ms, or all of them without. True once none is left. A job is a coroutine that
-- may stop after each row it reads. One that raises is reported and left.
function Index:Step(ms)
    local till = ms and debugprofilestop() + ms
    self.each = self.each or function()
        if self.till and debugprofilestop() >= self.till then coroutine.yield() end
    end
    self.till = till
    while self.jobs[1] do
        self.co = self.co or coroutine.create(self.jobs[1].run)
        local ok, err = Daylight.KeepRows(Controls.Describe, self.each, coroutine.resume, self.co)
        if not ok then Daylight.Run(error, err, 0) end
        if coroutine.status(self.co) == "dead" then
            self.co = nil
            if table.remove(self.jobs, 1).page then self.unread = self.unread - 1 end
        end
        if till and debugprofilestop() >= till then break end
    end
    return not self.jobs[1]
end

-- The rows that hold every word of text, best first, those alike in page order. listed is the set
-- of module ids shown now.
function Index:Find(text, listed)
    local words = wordsOf(text)
    if not words then return {} end
    local n, whole = #words, plain(text)
    local by = {}
    for i = 0, 4 * n do by[i] = {} end
    for _, row in ipairs(self.rows) do
        if not row.off and listed[row.place.id] and not self:Old(row) then
            local sum, told = 0, not row.tips or row.told == self.asked
            for i = 1, n do
                local f = fit(row, words[i], told)
                if not f then sum = nil break end
                sum = sum + f
            end
            if sum then
                local list = by[row.low == whole and 0 or sum]
                list[#list + 1] = row
            end
        end
    end
    local out = by[0]
    for i = n, 4 * n do
        for _, row in ipairs(by[i]) do out[#out + 1] = row end
    end
    return out
end

-- Where a row sits, as its result says it: page, section, card.
function Search.Where(row)
    local p = row.place
    if not row.r then return p.page end
    local out = p.page .. " / " .. p.section
    if p.card and p.card ~= "" and p.card ~= p.section then out = out .. " / " .. p.card end
    return out
end

-- == The Inset Sweep ==

-- Its reach runs on Construct.SweepEase and its opacity on CSS's ease.
local function drawSweep(S)
    local q, box = S.sweep, S.rect
    if not box then return end
    local slide = Layout.Px(Style.SHELL.search.slide, S.s) * (1 - q.k)
    local w = floor(box.w * q.k - slide + 0.5)
    q.clip:SetShown(w > 0 and q.a > 0)
    if w <= 0 then return end
    q.clip:SetWidth(Geometry.Px(q.clip, w))
    q.art:ClearAllPoints()
    Geometry.At(q.art, q.clip, -slide, 0, box.w, box.h)
    q.art:SetAlpha(q.a)
end

-- Opens or closes it from what is drawn now, at once with Daylight UI's motion off.
local function sweep(S, on)
    local q, to = S.sweep, on and 1 or 0
    q.driver:SetScript("OnUpdate", nil)
    if not Daylight.MotionOn() or not S.box:IsVisible() then
        q.k, q.a = to, to
        return drawSweep(S)
    end
    local k, a, ms, dur = q.k, q.a, 0, on and Style.SHELL.search.open or Style.SHELL.search.close
    q.driver:SetScript("OnUpdate", function(self, dt)
        ms = ms + dt * 1000
        local t = Daylight.MotionOn() and min(1, ms / dur) or 1
        if t >= 1 then self:SetScript("OnUpdate", nil) end
        q.k = t >= 1 and to or k + (to - k) * Construct.SweepEase(t)
        q.a = t >= 1 and to or a + (to - a) * Construct.CssEase(t)
        drawSweep(S)
    end)
end

-- == The field and its results ==

local View = {}
View.__index = View

-- The search of one window. parent: the window's frame. o: level (the field's frame level), scroll (the center's
-- ScrollFrame), modules() (the pages listed now, their defs in order), group(id), enter() and leave(quiet) (the center
-- shows the results, or the page again), count (the text over the results), counted() (it changed), pick(row), escape() (Escape with nothing typed) and
-- scrolled() (the results' height changed).
function Search.New(parent, o)
    local S = setmetatable({ parent = parent, o = o, index = Search.NewIndex(o.group), text = "", results = {}, slots = {},
        sel = 1, s = 1 }, View)
    local box = CreateFrame("Frame", nil, parent)
    S.box = box
    box:SetFrameLevel(o.level)
    box:EnableMouse(true)
    S.view = Render.NewView(box, { id = "field", level = o.level })

    local clip = CreateFrame("Frame", nil, box)
    clip:SetFrameLevel(o.level + 1)
    clip:SetClipsChildren(true)
    clip:SetPoint("TOPLEFT")
    clip:SetPoint("BOTTOMLEFT")
    local art = CreateFrame("Frame", nil, clip)
    S.sweep = { clip = clip, art = art, k = 0, a = 0, driver = CreateFrame("Frame", nil, box),
        view = Render.NewView(art, { id = "sweep", level = o.level + 1 }) }

    S.glyph = Render.NewView(box, { id = "glyph", level = o.level + 2 })
    local e = Controls.Edit(box, "LEFT")
    S.edit = e
    e:SetFrameLevel(o.level + 3)
    e:SetMaxLetters(60)
    S.hint = Render.Text(box, "GameFontHighlightSmall", Style.SHELL.muted)
    S.hint:SetText("Find a setting")

    box:SetScript("OnMouseDown", function() e:SetFocus() end)
    e:SetScript("OnEnter", function() Controls.ClearForeignTip(e) end)
    e:SetScript("OnTextChanged", function(self) S:Query(self:GetText() or "") end)
    e:SetScript("OnEnterPressed", function() S:Enter() end)
    e:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        if not S:Clear() then o.escape() end
    end)
    e:SetScript("OnArrowPressed", function(_, key)
        if key == "UP" then S:Move(-1) elseif key == "DOWN" then S:Move(1) end
    end)

    -- A click elsewhere and a fight's start take the keyboard back; what is typed stays. A fight's end
    -- frees rows a fight disables, so their tooltips are read again.
    local watch = CreateFrame("Frame", nil, box)
    S.watch = watch
    watch:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_ENABLED" then return S:Changed() end
        if event == "GLOBAL_MOUSE_DOWN" and box:IsMouseOver() then return end
        e:ClearFocus()
    end)
    e:SetScript("OnEditFocusGained", function()
        S.entered = nil
        watch:RegisterEvent("GLOBAL_MOUSE_DOWN")
        watch:RegisterEvent("PLAYER_REGEN_DISABLED")
        watch:RegisterEvent("PLAYER_REGEN_ENABLED")
        sweep(S, true)
        S:Paint()
        S:Read()
    end)
    e:SetScript("OnEditFocusLost", function()
        watch:UnregisterEvent("GLOBAL_MOUSE_DOWN")
        watch:UnregisterEvent("PLAYER_REGEN_DISABLED")
        watch:UnregisterEvent("PLAYER_REGEN_ENABLED")
        sweep(S, false)
        S:Paint()
    end)

    S.child = CreateFrame("Frame", nil, o.scroll)
    S.child:Hide()
    S.count = o.count
    S.driver = CreateFrame("Frame", nil, parent)
    o.scroll:HookScript("OnVerticalScroll", function() if S.on then S:Fill() end end)
    return S
end

-- Draws the glyph, and the hint while nothing is typed.
function View:Paint()
    ns.Passage.Frame(self.hint, self.text == "")
    if not self.rect then return end
    local n, list = Layout.Px(Style.SHELL.search.glyph, self.s), Style.PanelContext(nil, Style.Accent())
    list.colors.rest = Style.SHELL.muted
    local x, y = Layout.Px(Style.SHELL.search.pad, self.s), floor((self.rect.h - n) / 2)
    for i, r in ipairs(Construct.IconInk("search", n, Controls.ICON.stroke)) do
        list[i] = { key = "g" .. i, host = "glyph", role = "body", layer = "ARTWORK", sub = 0, x = x + r.x, y = y + r.y, w = r.w,
            h = 1, alpha = r.a, tint = { a = self.edit:HasFocus() and "accent" or "rest" } }
    end
    Render.Execute(self.glyph, list)
end

-- Places the field in the window's head, titleH px tall, its right end right px in from the window's and at most room px wide.
function View:Layout(titleH, right, s, font, room)
    local Q, K, box = Style.SHELL.search, Style.KIT, self.box
    local w, h = min(room, Layout.Px(Q.width, s)), Layout.Px(Q.height, s)
    self.s, self.rect = s, { w = w, h = h }
    box:ClearAllPoints()
    box:SetPoint("TOPRIGHT", self.parent, "TOPRIGHT", -Geometry.Px(box, right), -Geometry.Px(box, floor((titleH - h) / 2)))
    box:SetSize(Geometry.Px(box, w), Geometry.Px(box, h))
    Render.Execute(self.view, Shell.SearchField("field", w, h))
    drawSweep(self)
    Render.Execute(self.sweep.view, Shell.SearchSweep("sweep", w, h, Style.Accent()))
    local x = Layout.Px(Q.pad, s) + Layout.Px(Q.glyph, s) + Layout.Px(Q.gap, s)
    self.edit:ClearAllPoints()
    Geometry.At(self.edit, box, x, 0, w - x - Layout.Px(Q.pad, s), h)
    Render.Font(self.edit, font, Layout.Px(K.small, s))
    Render.TextColor(self.edit, Style.SHELL.text)
    Render.Font(self.hint, font, Layout.Px(K.small, s))
    self.hint:ClearAllPoints()
    self.hint:SetPoint("LEFT", box, "LEFT", Geometry.Px(box, x), 0)
    self:Paint()
end

-- == Searching ==

-- Reads the pages, a few ms a frame, and what may have changed on those read. Results fill in, and
-- what is read again leaves them until it is.
function View:Read()
    local ix = self.index
    if ix:Begun() and ix:Again() and self.on then self:Look(true) end
    ix:Want(self.o.modules())
    if not ix:Busy() then return end
    local since = 0
    self.driver:SetScript("OnUpdate", function(d, dt)
        since = self.typed and 0 or since + dt

        -- Every frame reads at least one row. One with a typed letter or a look in it reads little
        -- more, unless it is a long one.
        local look = self.on and since >= Search.AGAIN
        local ms = max(Search.BUDGET, dt * 1000 * Search.SHARE)
        if self.typed or look then ms = ms - Search.BUDGET end
        self.typed = nil
        local done = ix:Step(ms)
        if done then d:SetScript("OnUpdate", nil) end
        if self.on and (done or look) then
            since = 0
            self:Look(true)
        end
        if self.entered and (done or ix:Settled() and self.results[1]) then self:Enter() end
    end)
end

-- Whether the player is searching: the field has the keyboard, or results show.
function View:Active() return self.on == true or self.edit:HasFocus() end

-- A setting changed: what it hides or renames is read again, now while the player searches, else
-- when the field next takes the keyboard.
function View:Changed()
    if self:Active() then self:Read() end
end

-- The text typed is now text.
function View:Query(text)
    if text == self.text then return end
    self.text, self.entered, self.typed = text, nil, true
    self:Paint()
    local on = wordsOf(text) ~= nil
    if on ~= (self.on == true) then
        self.on = on
        if on then self.o.enter() else self.o.leave() end
    end
    if on then self:Look() end
end

-- Clears the search and lets the keyboard go; the page is back. quiet: the caller lays the center out. False when there was none.
function View:Clear(quiet)
    if self.text == "" then return false end
    local on = self.on
    self.text, self.on, self.entered = "", nil, nil
    self.edit:SetText("")
    self.edit:ClearFocus()
    self:Paint()
    if on then self.o.leave(quiet) end
    return true
end

-- Lets the keyboard go; the search stays (the window went out of sight, still open).
function View:Rest() self.edit:ClearFocus() end

-- Lets the keyboard go and forgets the search (the window closed). The page is laid out whole again,
-- so the window may be shown by any means.
function View:Close()
    self:Rest()
    self:Clear()
    self.driver:SetScript("OnUpdate", nil)
end

-- Finds the results for the text. keep holds the scroll and the row the arrows moved to (want), also
-- while that row is out of the results to be read again.
function View:Look(keep)
    local listed = {}
    for _, m in ipairs(self.o.modules()) do listed[m.id] = true end
    if not keep then self.want = nil end
    self.results, self.sel = self.index:Find(self.text, listed), 1
    if self.want then
        for i, row in ipairs(self.results) do if row == self.want then self.sel = i end end
    end
    if not keep then self.o.scroll:SetVerticalScroll(0) end
    self:Size()
    self:Fill()
end

-- The results' own height, and the line over them.
function View:Size()
    if not self.w then return end
    local n = #self.results
    self.count:SetText(n == 0 and (self.index:Busy() and "Reading the pages" or "No matching settings")
        or n .. (n == 1 and " matching setting" or " matching settings"))
    self.o.counted()
    self.child:SetHeight(Geometry.Px(self.child, max(1, ceil(n / self.cols) * self.pitch)))
    self.o.scrolled()
end

-- Lays the results out from x, y in a center viewH px tall, in cols columns w px wide, gap px apart.
function View:Results(o, viewH, s, font)
    local R, K, c = Style.SHELL.result, Style.KIT, self.child
    self.x, self.top, self.w, self.cols, self.gap = o.x, o.y, o.w, o.cols, o.gap
    self.viewH, self.s, self.font = viewH, s, font
    self.h = 2 * Layout.Px(R.pad, s) + Layout.Px(K.text, s) + Layout.Px(R.inner, s) + Layout.Px(K.small, s)
    self.pitch = self.h + self.gap
    c:SetWidth(Geometry.Px(c, self.cols * (self.w + self.gap)))
    for _, b in ipairs(self.slots) do b.key = nil end
    self:Size()
    self:Fill()
end

-- The top of result i, in px.
function View:RowTop(i) return self.top + floor((i - 1) / self.cols) * self.pitch end

local function newSlot(S)
    local b = CreateFrame("Button", nil, S.child)
    b.panel = ns.Sheet.Panel(b)
    b.ring = Render.Ink(b, "BACKGROUND", 3)
    b.tag = Controls.Plate(b)
    b.page = Render.Text(b, "GameFontHighlightSmall", Style.COMIC.ink)
    b.page:SetDrawLayer("OVERLAY", 2)
    b.label = Render.Text(b, "GameFontHighlightSmall", Style.SHELL.text)
    b.where = Render.Text(b, "GameFontHighlightSmall", Style.SHELL.secondary)
    for _, fs in ipairs({ b.label, b.where }) do
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
    end

    -- A click opens the row the press was on, whichever the button shows by its release.
    b:SetScript("OnMouseDown", function(_, button)
        S.entered = nil
        if button == "LeftButton" then b.pressed = b.row end
    end)
    b:SetScript("OnClick", function()
        local row = b.pressed or b.row
        b.pressed = nil
        S:Pick(row)
    end)
    local function relit(_, share)
        b.light = share
        S:Fill()
    end
    b:SetScript("OnEnter", function()
        Controls.ClearForeignTip(b)
        ns.Passage.Light(b, true, relit)
    end)
    b:SetScript("OnLeave", function() ns.Passage.Light(b, false, relit) end)
    b:Hide()
    return b
end

-- Sizes slot b, places its two lines and its page's name on a paper tag at the right.
local function shapeSlot(S, b, w)
    local R, K = Style.SHELL.result, Style.KIT
    local pad, tp, unit = Layout.Px(R.pad, S.s), Layout.Px(K.text, S.s), Geometry.Px(b, 1)
    Render.Font(b.label, S.font, tp)
    Render.Font(b.where, S.font, Layout.Px(K.small, S.s))
    Render.Font(b.page, ns.Media.HeadingKey(), Layout.Px(K.small, S.s))
    local tw = ceil((b.page:GetUnboundedStringWidth() or 0) / unit) + 2 * pad
    local th = tp + Layout.Px(R.inner, S.s)
    Controls.PlatePaint(b.tag, b, { x = w - pad - tw, y = floor((S.h - th) / 2), w = tw, h = th }, S.s, Style.COMIC.paper, 0)
    b.page:ClearAllPoints()
    b.page:SetPoint("CENTER", b, "TOPLEFT", (w - pad - tw / 2) * unit, -S.h / 2 * unit)
    for fs, y in pairs({ [b.label] = pad, [b.where] = pad + tp + Layout.Px(R.inner, S.s) }) do
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", b, "TOPLEFT", pad * unit, -y * unit)
        fs:SetWidth(max(1, w - 3 * pad - tw) * unit)
    end
end

-- A row's label with the words typed in gold.
local function told(label, words)
    local low, marks = label:lower(), {}
    for _, w in ipairs(words or {}) do
        local a, z = find(low, w.any, 1, true)
        if a then marks[#marks + 1] = { a, z } end
    end
    table.sort(marks, function(a, b) return a[1] < b[1] end)
    local out, at = "", 1
    for _, m in ipairs(marks) do
        if m[1] >= at then
            out = out .. label:sub(at, m[1] - 1) .. Style.TextCode(Style.COMIC.gold, label:sub(m[1], m[2]))
            at = m[2] + 1
        end
    end
    return out .. label:sub(at)
end

-- Draws the results in view: one button for each, used again as the list scrolls.
function View:Fill()
    if not self.w then return end
    local c, w, accent = self.child, self.w, Style.Accent()
    local unit, words = Geometry.Px(c, 1), wordsOf(self.text)
    local first = self.cols * max(0, floor((self.o.scroll:GetVerticalScroll() / unit - self.top) / self.pitch))
    local n = self.cols * (ceil(self.viewH / self.pitch) + 1)
    for i = 1, max(n, #self.slots) do
        local at = first + i
        local row = i <= n and self.results[at] or nil
        local b = self.slots[i]
        if row and not b then
            b = newSlot(self)
            self.slots[i] = b
        end
        if b then ns.Passage.Frame(b, row ~= nil) end
        if row then
            b.row = row
            local label, page, where = row.label, row.place.page, Search.Where(row)
            if b.said ~= label or b.placed ~= where or b.asked ~= self.text then
                if b.page:GetText() ~= page then b.key = nil end
                b.said, b.placed, b.asked = label, where, self.text
                b.label:SetText(told(label, words))
                b.where:SetText(where)
                b.page:SetText(page)
            end
            if not b.key then shapeSlot(self, b, w) end
            if b.at ~= at or not b.key then
                b.at = at
                b:ClearAllPoints()
                Geometry.At(b, c, self.x + (at - 1) % self.cols * (w + self.gap), self:RowTop(at), w, self.h)
            end
            local light, picked = b.light or 0, at == self.sel
            local key = table.concat({ w, self.h, unit, light, tostring(picked), Style.ToHex(accent) }, ":")
            if b.key ~= key then
                b.key = key
                local R, all, line = Style.SHELL.result, ns.Sheet.Square(0, 0, w, self.h), Layout.Px(Style.COMIC.button.line, self.s)
                ns.Sheet.PanelPaint(b.panel, b, w, self.h, all, Style.Toward(R.fill, R.hover, picked and 1 or light), self.s, line)
                Render.InkPaint(b.ring, b, w, self.h, all, -Layout.Px(Style.KIT.lit, self.s), 0, accent, picked and 1 or light)
            end
        end
    end
end

-- Moves the picked result by, into view.
function View:Move(by)
    local n = #self.results
    if not self.on or n == 0 then return end
    self.sel = max(1, min(n, self.sel + by))
    self.want, self.entered = self.sel > 1 and self.results[self.sel] or nil, nil
    local unit, scroll = Geometry.Px(self.child, 1), self.o.scroll
    local y, at = self:RowTop(self.sel), scroll:GetVerticalScroll() / unit
    if self.sel <= self.cols then y = 0 end
    if y < at then at = y elseif y + self.h > at + self.viewH then at = y + self.h - self.viewH end
    scroll:SetVerticalScroll(at * unit)
    self.o.scrolled()
    self:Fill()
end

-- Enter gives the keyboard back and opens the picked result. While rows are read a better one may
-- still come, and with no result yet a tooltip may still match, so it waits (entered) until they are.
-- Another text, a result pressed, the field used again and the search's end call it off.
function View:Enter()
    self.edit:ClearFocus()
    if not self.on then return end
    local ix = self.index
    if ix:Settled() then self:Look(true) end
    self.entered = not ix:Settled() or ix:Busy() and not self.results[1] or nil
    local row = self.results[self.sel]
    if row and not self.entered then self:Pick(row) end
end

-- Opens row, or when it is hidden by now looks for the results again.
function View:Pick(row)
    self.edit:ClearFocus()
    self.entered = nil
    if not self.index:Shows(row) then return self:Changed() end
    self.o.pick(row)
end

-- == The mark ==

-- Marks the w by h px at x, y of parent in the class color. It fades in, holds and fades out; with Daylight UI's
-- motion off it goes at once.
function View:Mark(parent, x, y, w, h, s)
    local f, T = self.mark, Style.SHELL.mark
    if not f then
        f = CreateFrame("Frame", nil, parent)
        self.mark = f
        self.markView = Render.NewView(f, { id = "marker" })
        f:SetScript("OnHide", function(m) m:SetScript("OnUpdate", nil); m:Hide() end)
    end
    f:Hide()
    f:SetParent(parent)
    f:SetFrameLevel(parent:GetFrameLevel() + 1)
    f:ClearAllPoints()
    Geometry.At(f, parent, x, y, w, h)
    Render.Execute(self.markView, ns.Shell.Reveal("marker", w, h, Layout.Px(Style.SHELL.reveal.line, s), Style.Accent()))
    f:SetAlpha(1)
    f:Show()
    ns.Passage.In(f)
    local t = 0
    f:SetScript("OnUpdate", function(m, dt)
        t = t + dt
        if t < T.hold then return end
        local left = Daylight.MotionOn() and 1 - (t - T.hold) / T.fade or 0
        if left <= 0 then return m:Hide() end
        m:SetAlpha(left)
    end)
end
