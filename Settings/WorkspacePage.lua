-- The settings window's comic page (Study 091 A, header Z; Style.SHEET): where each panel stands, the panels, the name tags over the
-- preview and the strip of sections. Workspace.lua fills them.
--
--   Page.Places   where everything stands in a window of a size
--   Page.New      the grounds and the tags
--   Page.Tabs     the strip's sections, those with no room under More
--   Page.Options  the preview's inputs in a small window, under a button
--   Page.Counter  the strip's gold plate during a search

local _, ns = ...
if not ns.ready then return end

local Render, Style, Layout, Geometry, Controls, Sheet, Media, Art =
    ns.Render, ns.Style, ns.Layout, ns.Geometry, ns.Controls, ns.Sheet, ns.Media, ns.ControlArt
local floor, max, min = math.floor, math.max, math.min

local Page = {}
ns.WorkspacePage = Page

-- The width of text fs in frame f's physical px.
local function wide(fs, f)
    local unit = Geometry.Px(f, 1)
    return unit > 0 and math.ceil((fs:GetUnboundedStringWidth() or 0) / unit) or 0
end

-- == Places ==

-- What stands round the page, in px at scale s: x and right beside it, top and bottom.
local function margins(s)
    local S = Style.SHEET
    local out = Layout.Px(S.edge, s) + Layout.Px(S.gutter, s) + Layout.Px(S.line, s)
    local step = Layout.Px(S.gutter, s) + 2 * Layout.Px(S.line, s)
    return out + Layout.Px(S.rail, s) + step, out, Layout.Px(S.head, s) + out - Layout.Px(S.edge, s),
        Layout.Px(S.foot, s) + out - Layout.Px(S.edge, s), step
end

-- The places of a W by H px window at local scale s, each { x, y, w, h } in px from its top left. o: want, the height its preview asks for,
-- and aside, the least height of the preview's inputs. high is the splash's height, rise how far its foot rises. aside is nil in a window
-- too narrow for it. room is the tallest the preview can stand.
function Page.Places(W, H, s, o)
    local S = Style.SHEET
    local function P(n) return Layout.Px(n, s) end
    local x, right, top, bottom, step = margins(s)
    local w, foot = W - right - x, H - bottom
    local over = w >= P(S.aside.least)
    local strip, spare = P(S.tabs.high), P(S.world.top) + P(S.world.foot)
    local least = P(over and S.splash.high or S.splash.small)
    local most = max(least, foot - top - strip - 2 * step - P(S.cards))
    local high = max(least, min(most, max((o.want or 0) + spare, over and o.aside or 0)))
    local side = over and P(S.aside.width) + P(S.aside.lean) or 0
    local pad, bar, y = P(S.world.pad), P(S.column.bar), top + high + step
    local cols = w - bar - step >= 2 * P(S.column.least) and 2 or 1
    return {
        s = s, step = step, high = high, rise = P(S.splash.rise), room = most - spare,
        rail = { x = right, y = top, w = P(S.rail), h = foot - top },
        splash = { x = x, y = top, w = w, h = high },
        world = { x = x + pad, y = top + P(S.world.top), w = w - side - 2 * pad, h = high - spare },
        aside = over and { x = x + w - side, y = top, w = side, h = high, lean = P(S.aside.lean) } or nil,
        strip = { x = x, y = y, w = w, h = strip },
        cards = { x = x, y = y + strip + step, w = w - bar, h = max(1, foot - y - strip - step), cols = cols,
            col = floor((w - bar - (cols - 1) * step) / cols) },
    }
end

-- The least window, px at scale s, whose page is w px wide, its rail tall px and its preview's inputs aside px.
function Page.Need(s, w, tall, aside)
    local S = Style.SHEET
    local x, right, top, bottom, step = margins(s)
    local art = max(Layout.Px(S.splash.small, s), aside)
    return x + w + right, top + bottom + max(tall, art + Layout.Px(S.tabs.high, s) + Layout.Px(S.cards, s) + 2 * step)
end

-- == The grounds and the tags ==

local View = {}
View.__index = View

function Page.New(f)
    local tags = CreateFrame("Frame", nil, f)
    tags:SetAllPoints(f)
    tags:SetFrameLevel(f:GetFrameLevel() + 8)
    local v = setmetatable({ frame = f, tags = tags, box = Sheet.Box(f), page = Sheet.Page(f), head = Sheet.Head(f), foot = Sheet.Foot(f),
        rail = Sheet.Panel(f, nil, 3), splash = Sheet.Splash(f, nil, 3), aside = Sheet.Panel(f, "BORDER", -4), strip = Sheet.Panel(f, nil, 3),
        stripAt = CreateFrame("Frame", nil, f), asideAt = CreateFrame("Frame", nil, f),
        plate = Sheet.Panel(tags, nil, -4), paper = Sheet.Panel(tags, nil, -4), tag = Sheet.Panel(tags) }, View)
    v.crumb = Render.Text(tags, "GameFontHighlightSmall", Style.SHELL.text)
    v.title = Render.Text(tags, "GameFontHighlightLarge", Style.COMIC.ink)
    v.summary = Render.Text(tags, "GameFontHighlightSmall", Style.COMIC.ink)
    v.summary:SetWordWrap(false)
    v.summary:SetJustifyH("LEFT")
    return v
end

-- Draws the grounds of a W by H px window, its places pl, its splash in scene. live (a grip drag step): not those that hang from the
-- window's sides, which follow it.
function View:Ground(W, H, pl, scene, live)
    local S, f, s = Style.SHEET, self.frame, pl.s
    self.W, self.H, self.pl = W, H, pl
    local r, t, a, b = pl.rail, pl.strip, pl.aside, pl.splash
    Sheet.HeadPaint(self.head, W, H, s, live)
    if not live then
        Sheet.BoxPaint(self.box, W, H, s)
        Sheet.PagePaint(self.page, W, H, s)
        Sheet.FootPaint(self.foot, W, H, s)
        Sheet.PanelPaint(self.rail, f, W, H, Sheet.Square(r.x, r.y, r.w, r.h), S.side, s)
    end
    self:Scene(scene, live)

    -- Each of these two hangs from a frame of its own size, so one that only moves is not painted again.

    Geometry.At(self.stripAt, f, t.x, t.y, t.w, t.h)
    if not live then Sheet.PanelPaint(self.strip, self.stripAt, t.w, t.h, { { 0, 0 }, { t.w, -pl.rise }, { t.w, t.h }, { 0, t.h } }, S.raised, s) end
    if a then
        Geometry.At(self.asideAt, f, a.x, a.y, a.w, a.h)
        Sheet.PanelPaint(self.aside, self.asideAt, a.w, a.h, { { a.lean, 0 }, { a.w, 0 }, { a.w, a.h - pl.rise },
            { 0, a.h - floor(pl.rise * (a.x - b.x) / b.w) } }, S.side, s)
    end
    Sheet.PanelShown(self.aside, a ~= nil)
end

-- Draws the splash in scene, its rays from the middle of the preview. live: as Ground's.
function View:Scene(scene, live)
    local pl = self.pl
    local b, w = pl.splash, pl.world
    Sheet.SplashPaint(self.splash, self.frame, self.W, self.H, { b.x, b.y, b.w, b.h }, { scene = scene, rise = pl.rise,
        x = (w.x + w.w / 2 - b.x) / b.w }, pl.s, live)
end

-- Sets the tags' words, their fonts at scale s and what they measure.
function View:Words(group, title, summary, s, font)
    local S, heading = Style.SHEET, Media.HeadingKey()
    self.crumb:SetText(group)
    self.title:SetText(title)
    self.summary:SetText(summary)
    Render.Font(self.crumb, heading, Layout.Px(S.group.text, s))
    Render.Font(self.title, heading, Layout.Px(S.name.text, s))
    Render.Font(self.summary, font, Layout.Px(S.note.text, s))
    self.titleW = wide(self.title, self.tags) + Layout.Px(S.name.x + S.name.room, s)
    self.crumbW = wide(self.crumb, self.tags) + 2 * Layout.Px(S.group.pad, s)
    self.noteW = summary ~= "" and wide(self.summary, self.tags) + 2 * Layout.Px(S.note.x, s) or 0
end

-- The px the two tags at the top take across.
function View:TagsPx(s) return self.titleW + self.crumbW + Layout.Px(Style.SHEET.line, s) end

-- The px the paper tag takes across.
function View:NoteW() return self.pl.aside ~= nil and min(self.noteW, self.pl.world.w) or 0 end

-- Draws the tags in their places. The paper one stands only beside the inputs.
function View:Tags()
    local S, f, W, H, pl = Style.SHEET, self.frame, self.W, self.H, self.pl
    local s, b, unit = pl.s, pl.splash, Geometry.Px(self.tags, 1)
    local function P(n) return Layout.Px(n, s) end
    local function put(fs, x, y)
        fs:ClearAllPoints()
        fs:SetPoint("LEFT", f, "TOPLEFT", x * unit, -y * unit)
    end
    local x, y, w = b.x, b.y, self.titleW
    local gx, gw, gh, lean = x + w + P(S.line), self.crumbW, P(S.group.high), P(S.group.lean)
    Sheet.PanelPaint(self.plate, f, W, H, { { gx, y }, { gx + gw, y }, { gx + gw - lean, y + gh }, { gx - lean, y + gh } }, S.plate, s)
    put(self.crumb, gx + P(S.group.pad) - floor(lean / 2), y + gh / 2)
    local nh = P(S.name.high)
    Sheet.PanelPaint(self.tag, f, W, H, { { x, y }, { x + w, y }, { x + w - P(S.name.lean), y + nh }, { x, y + nh } }, Style.COMIC.gold, s)
    put(self.title, x + P(S.name.x), y + nh / 2)

    local nw = self:NoteW()
    local shown = nw > 0
    if shown then
        local h = P(S.note.high)
        local ny = y + b.h - P(S.note.foot) - h
        Sheet.PanelPaint(self.paper, f, W, H, { { x, ny }, { x + nw, ny }, { x + nw - P(S.group.lean), ny + h }, { x, ny + h } }, S.paper, s)
        put(self.summary, x + P(S.note.x), ny + h / 2)
        self.summary:SetWidth((nw - 2 * P(S.note.x) + 1) * unit)
    end
    Sheet.PanelShown(self.paper, shown)
    self.summary:SetAlpha(shown and 1 or 0)
end

-- == The strip of sections ==

Page.MORE = "More"

-- o: choices() -> { { value, text } }, get(), set(v). The picked section stands on a plate in the accent. A section with no room is in the
-- list under More, which has the picked one's name while it is one of those.
function Page.Tabs(parent, o)
    local f = CreateFrame("Frame", nil, parent)
    local c = { frame = f, o = o, kind = "tabs", slots = {}, hidden = {} }

    local function dress(b)
        local on, lit = b.on or 0, b.light or 0
        b.under:SetAlpha(on)
        local rest = Style.Toward(Style.SHELL.muted, Style.SHELL.text, lit)
        Render.TextColor(b.text, on >= 0.5 and Style.Letters(Style.Accent()) or rest)
    end
    local function pick(v)
        Controls.ClosePopup()
        Controls.Focus(c)
        Controls.Set(c, v)
    end
    local function more(b)
        Controls.Menu(b, { choices = function() return c.hidden end, get = o.get, set = o.set, x = 0, y = b.h, w = b.w, s = c.s, font = c.font, hit = b })
    end
    local function slot(i)
        local b = c.slots[i]
        if b then return b end
        b = CreateFrame("Button", nil, f)
        b.under = CreateFrame("Frame", nil, b)
        b.under:SetAllPoints(b)
        b.under:SetAlpha(0)
        b.plate = Controls.Plate(b.under)
        b.over = CreateFrame("Frame", nil, b)
        b.over:SetAllPoints(b)
        b.over:SetFrameLevel(b.under:GetFrameLevel() + 1)
        b.text = Render.Text(b.over, "GameFontHighlightSmall", Style.SHELL.muted)
        b.view = Render.NewView(b.over, { id = "c", on = b.over })
        b:SetScript("OnClick", function() if b.more then more(b) else pick(b.value) end end)
        local function relit(_, share)
            b.light = share
            dress(b)
        end
        b:SetScript("OnEnter", function()
            Controls.ClearForeignTip(b)
            ns.Passage.Light(b, true, relit)
        end)
        b:SetScript("OnLeave", function() ns.Passage.Light(b, false, relit) end)
        c.slots[i] = b
        return b
    end

    -- Sets slot i to a section's name, or to More's. Returns the px it takes with its gap.
    local function set(i, x, value, text, on, isMore)
        local S, s, b = Style.SHEET.tabs, c.s, slot(i)
        local pad, cv = Layout.Px(S.pad, s) + (on and Layout.Px(S.gap, s) / 4 or 0), Layout.Px(Style.KIT.chevron, s)
        b.value, b.more = value, isMore
        Render.Font(b.text, on and Media.HeadingKey() or c.font, Layout.Px(S.text, s))
        b.text:SetText(text)
        b.w, b.h = floor(wide(b.text, f) + 2 * pad + (isMore and cv + pad or 0)), Layout.Px(S.plate, s)
        b:ClearAllPoints()
        Geometry.At(b, f, x, floor((c.h - b.h) / 2), b.w, b.h)
        b.text:ClearAllPoints()
        b.text:SetPoint("LEFT", b, "LEFT", Geometry.Px(b, pad), 0)
        Controls.PlatePaint(b.plate, b.under, { x = 0, y = 0, w = b.w, h = b.h }, s, Style.Accent(), 0)
        local list = Style.PanelContext({ mark = on and Style.Letters(Style.Accent()) or Style.Accent() })
        if isMore then Art.Chevron(list, { x = 0, y = 0, w = b.w, h = b.h }, cv, pad, false, "mark", 1, 2) end
        Render.Execute(b.view, list)
        ns.Passage.Light(b.under, on, function(_, share)
            b.on = share
            dress(b)
        end, not b:IsVisible())
        dress(b)
        ns.Passage.Frame(b, true)
        return b.w + floor(Layout.Px(S.gap, s) / 2)
    end

    function c:Key(key)
        local list, at = o.choices(), nil
        for i, ch in ipairs(list) do if ch[1] == o.get() then at = i end end
        local to = key == "LEFT" and max(1, (at or 1) - 1) or key == "RIGHT" and min(#list, (at or 0) + 1) or key == "HOME" and 1
            or key == "END" and #list or nil
        if not (to and list[to]) then return false end
        if to ~= at then Controls.Set(self, list[to][1]) end
        return true
    end

    -- How many sections stand in the strip: all of them, or those that leave More its room.
    local function fit()
        local room = c.room
        local n, free = #room.widths, c.w - 2 * room.gap
        if room.all <= free then return n end
        free, n = free - room.longest - Layout.Px(Style.KIT.chevron, c.s) - room.gap, 0
        while n < #room.widths and free >= room.widths[n + 1] do
            n = n + 1
            free = free - room.widths[n]
        end
        return n
    end

    -- live (a grip drag step): the names stay as they are drawn while as many of them fit.
    function c:Layout(x, y, w, h, s, live)
        self.s, self.w, self.h = s, w, h
        Geometry.At(f, parent, x, y, w, h)
        if live and self.room and fit() == self.shown then return end
        self:Refresh()
    end

    function c:Refresh()
        if not self.s then return end
        local S, s, list, now = Style.SHEET.tabs, self.s, o.choices(), o.get()
        local gap = Layout.Px(S.pad, s)

        local probe = slot(1)
        local function room(text, face)
            Render.Font(probe.text, face, Layout.Px(S.text, s))
            probe.text:SetText(text)
            return wide(probe.text, f) + 2 * gap + Layout.Px(S.gap, s)
        end
        local widths, all, longest = {}, 0, room(Page.MORE, Media.HeadingKey())
        for i, ch in ipairs(list) do
            widths[i] = max(room(ch[2], self.font), room(ch[2], Media.HeadingKey()))
            all, longest = all + widths[i], max(longest, widths[i])
        end
        self.room = { widths = widths, all = all, longest = longest, gap = gap }
        local n = fit()

        local at, more = gap, nil
        for i = 1, n do at = at + set(i, at, list[i][1], list[i][2], list[i][1] == now, false) end
        self.hidden = {}
        for i = n + 1, #list do
            self.hidden[#self.hidden + 1] = list[i]
            if list[i][1] == now then more = list[i][2] end
        end
        self.shown = n
        if n < #list then
            n = n + 1
            set(n, at, nil, more or Page.MORE, more ~= nil, true)
        end
        for i = n + 1, #self.slots do ns.Passage.Frame(self.slots[i], false) end
    end
    return c
end

-- == Preview options ==

-- The button that opens a box for the preview's inputs, over the page. The box closes with a second click on the button, a click elsewhere
-- and Escape (Close).
function Page.Options(parent)
    local f = CreateFrame("Frame", nil, parent)
    local c = { frame = f, box = Sheet.Box(f) }
    f:EnableMouse(true)
    ns.Passage.Frame(f, false)
    c.button = Controls.Button(parent, { label = "Preview options", run = function() c:Open(not ns.Passage.Shown(f)) end })
    f:SetScript("OnEvent", function()
        if not (f:IsMouseOver() or c.button.frame:IsMouseOver() or Controls.PopupShown()) then c:Open(false) end
    end)

    function c:Open(on)
        if on then f:RegisterEvent("GLOBAL_MOUSE_DOWN") else f:UnregisterEvent("GLOBAL_MOUSE_DOWN") end
        ns.Passage.Frame(f, on)
    end

    -- Closes the box. False when it was not open.
    function c:Close()
        if not ns.Passage.Shown(f) then return false end
        self:Open(false)
        return true
    end

    -- Places the button in the splash's low right corner and the w by h px box under it, for places pl.
    function c:Layout(pl, w, h, font)
        local S, s, b = Style.SHEET, pl.s, pl.splash
        local gap = Layout.Px(S.gutter, s)
        self.button.font = font
        local bw, bh = self.button:Need(s), Layout.Px(Style.SHELL.button.height, s)
        local right = b.x + b.w - gap
        local top = b.y + b.h - pl.rise - gap - bh
        self.button:Layout(right - bw, top, bw, s, bh)
        f:ClearAllPoints()
        Geometry.At(f, parent, right - w, top + bh + gap, w, h)
        Sheet.BoxPaint(self.box, w, h, s)
    end
    return c
end

-- == A search's count ==

-- A gold plate in the strip with a text in it, and a muted line at the strip's right end.
function Page.Counter(parent, line)
    local f = CreateFrame("Frame", nil, parent)
    local c = { frame = f, plate = Controls.Plate(f) }
    c.text = Render.Text(f, "GameFontHighlightSmall", Style.COMIC.ink)
    c.line = Render.Text(f, "GameFontHighlightSmall", Style.SHELL.muted)
    c.line:SetText(line)

    function c:Layout(x, y, w, h, s, font)
        self.s, self.w, self.h = s, w, h
        Geometry.At(f, parent, x, y, w, h)
        Render.Font(self.text, Media.HeadingKey(), Layout.Px(Style.KIT.text, s))
        Render.Font(self.line, font, Layout.Px(Style.SHEET.note.text, s))
        self.line:ClearAllPoints()
        self.line:SetPoint("RIGHT", f, "RIGHT", -Geometry.Px(f, Layout.Px(Style.KIT.gap, s)), 0)
        self:Refresh()
    end

    -- The plate round the text as it is now.
    function c:Refresh()
        if not self.s then return end
        local S, s = Style.SHEET, self.s
        local ph, pad, x = Layout.Px(S.tabs.plate, s), Layout.Px(S.group.pad, s), Layout.Px(S.tabs.pad, s)
        local pw = wide(self.text, f) + 2 * pad
        Controls.PlatePaint(self.plate, f, { x = x, y = floor((self.h - ph) / 2), w = pw, h = ph }, s, Style.COMIC.gold, 0)
        self.text:ClearAllPoints()
        self.text:SetPoint("LEFT", f, "LEFT", Geometry.Px(f, x + pad), 0)
        self.line:SetAlpha(pw + wide(self.line, f) + 4 * pad <= self.w and 1 or 0)
    end
    return c
end
