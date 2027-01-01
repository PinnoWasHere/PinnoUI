-- The cards of a settings page (Controls.Grid): its columns end level and no place is left empty (Study 091, the empty panels).

local stub = require("stub")
local O, W = require("settings_off"), require("settings_sweep")

-- The box of frame f in px of its page: left, top, width, height.
local function box(ns, f)
    local unit = ns.Geometry.Px(f, 1)
    local _, _, _, x, y = f:GetPoint(1)
    return x / unit, -y / unit, f:GetWidth() / unit, f:GetHeight() / unit
end

-- The cards that show on a page: { x, y, w, h, rows }, a row being { x, y, w, h, whole }.
local function cardsOf(ns, rows)
    local out, card = {}, nil
    for _, row in ipairs(rows) do
        if row.section then
            card = nil
            if row.section.frame:IsShown() then
                local x, y, w, h = box(ns, row.section.frame)
                card = { x = x, y = y, w = w, h = h, title = row.section.heading:GetText(), rows = {} }
                out[#out + 1] = card
            end
        elseif card then
            for _, c in ipairs(row.controls or {}) do
                if c and c.shown then card.rows[#card.rows + 1] = { x = c.rowX, y = c.rowTop, w = c.rowW, h = c.rowH } end
            end
        end
    end
    return out
end

-- The most px a card leaves empty under its rows, on either side of a wide one, and the card's title.
local function emptiest(cards, width)
    local most, title = 0, nil
    for _, card in ipairs(cards) do
        if card.rows[1] then
            local ends = {}
            for _, r in ipairs(card.rows) do
                local low = r.y + r.h
                local left = r.x < width / 3
                if left then ends[1] = math.max(ends[1] or 0, low) end
                if not left or r.w > width * 0.6 then ends[2] = math.max(ends[2] or 0, low) end
            end
            for side = 1, 2 do
                local empty = ends[side] and card.y + card.h - ends[side] or 0
                if empty > most then most, title = empty, card.title end
            end
        end
    end
    return most, title
end

-- The px of each column no card covers, between the first card's top and the last one's end, but for the gaps.
local function uncovered(cards, width, gap)
    local worst = 0
    for side = 0, 1 do
        local at = width * (0.25 + 0.5 * side)
        local spans, low = {}, 0
        for _, c in ipairs(cards) do
            low = math.max(low, c.y + c.h)
            if c.x <= at and at <= c.x + c.w then spans[#spans + 1] = c end
        end
        table.sort(spans, function(a, b) return a.y < b.y end)
        local y = cards[1] and cards[1].y or 0
        for _, c in ipairs(spans) do
            worst = math.max(worst, c.y - y - gap)
            y = c.y + c.h
        end
        worst = math.max(worst, low - y)
    end
    return worst
end

T.test("page cards: on every page both columns end level and no card holds an empty place", function()
    local ns = O.world("player.enabled", true)
    local C, last = ns.Controls, nil
    local grid = C.Grid
    C.Grid = function(p, rows, x, y, w, s, font, live, o)
        local h = grid(p, rows, x, y, w, s, font, live, o)
        if o and o.least then last = { rows = rows, o = o, w = w, s = s, page = p } end
        return h
    end
    local wrong, pages = {}, 0
    W.sweep(ns, function(_, id, label)
        if not last or last.o.cols ~= 2 then return end
        pages = pages + 1
        stub.RunTimers()
        local cards = cardsOf(ns, last.rows)
        local least = ns.Layout.Px(C.ROW.min, last.s)
        local hole, empty, title = uncovered(cards, last.w, last.o.gap), emptiest(cards, last.w)
        if hole > 2 then wrong[#wrong + 1] = ("%s, %s: a column is open for %d px"):format(id, label, hole) end
        if empty > (C.PAGE.most + 2) * least then wrong[#wrong + 1] = ("%s, %s: %s has %d px empty"):format(id, label, title, empty) end
        last = nil
    end)
    C.Grid = grid
    T.truthy(pages > 100, pages .. " pages")
    T.eq(table.concat(wrong, "\n"), "")
end)

local function page(ns, sizes)
    local parent, rows, on = CreateFrame("Frame", nil, UIParent), {}, {}
    for i, n in ipairs(sizes) do
        rows[#rows + 1] = { section = ns.Controls.Section(parent, { title = "Card " .. i }) }
        local controls = {}
        for k = 1, n do
            local key = i .. "." .. k
            controls[k] = ns.Controls.Check(parent, { label = key, get = function() return false end, set = function() end, hidden = function() return on[key] == false end })
        end
        rows[#rows + 1] = { controls = controls }
    end
    local function lay(least, cols)
        local h = ns.Controls.Grid(parent, rows, 0, 0, 900, 1, "general", false, { cols = cols or 2, gap = 12, least = least })
        stub.RunTimers()
        return h
    end
    return parent, rows, on, lay
end

T.test("page cards: a page with one card has its rows in two halves", function()
    local ns = O.world("player.enabled", true)
    local _, rows, _, lay = page(ns, { 8 })
    lay(100)
    local card = cardsOf(ns, rows)[1]
    T.eq(card.w, 900)
    T.eq(card.rows[4].x, card.rows[1].x)
    T.truthy(card.rows[5].x > 400, "the fifth row starts the right half")
    T.eq(card.rows[5].y, card.rows[1].y)
end)

T.test("page cards: the shorter column's last card ends with the other, and a card keeps its place when a row goes", function()
    local ns = O.world("player.enabled", true)
    local _, rows, on, lay = page(ns, { 5, 2, 2 })
    lay(100)
    local cards = cardsOf(ns, rows)
    T.eq(cards[1].x, 0)
    T.truthy(cards[2].x > 400 and cards[3].x > 400, "two short cards beside the long one")
    T.eq(cards[3].y + cards[3].h, cards[1].y + cards[1].h)
    on["2.2"] = false
    lay(100)
    local now = cardsOf(ns, rows)
    for i in ipairs(cards) do T.eq(now[i].x, cards[i].x, "card " .. i) end
    T.eq(now[3].y + now[3].h, now[1].y + now[1].h)
end)

T.test("page cards: the strip of rays fills the room under the cards, and goes when there is none", function()
    local ns = O.world("player.enabled", true)
    local parent, _, _, lay = page(ns, { 3, 3 })
    T.eq(lay(700), 700)
    local strip = parent.pinnoStrip
    local unit = ns.Geometry.Px(strip.frame, 1)
    local _, _, _, x, y = strip.frame:GetPoint(2)
    T.eq(math.floor(x / unit + 0.5), 900)
    T.eq(math.floor(-y / unit + 0.5), 700)
    T.eq(strip.splash.fill:GetAlpha(), 1)
    lay(60)
    T.eq(strip.splash.fill:GetAlpha(), 0)
    lay(700, 1)
    T.eq(strip.splash.fill:GetAlpha(), 1, "one column has it too")
end)

-- The rows of a page as text: each one's place and height, its control's frame and its card's height.
local function places(rows)
    local out = {}
    for _, row in ipairs(rows) do
        if row.section and row.section.frame:IsShown() then out[#out + 1] = "card " .. tostring(row.section.h or row.section.rowH) end
        for _, c in ipairs(row.controls or {}) do
            if c and c.shown then out[#out + 1] = table.concat({ c.kind, c.rowX, c.rowTop, c.rowW, c.rowH }, " ") end
        end
    end
    return table.concat(out, "\n")
end

T.test("page cards: rows under what the page shows are drawn just after it, where they were promised", function()
    local _, ns = stub.LoadPlugin({ module = true })
    stub.FireEvent("PLAYER_LOGIN")
    local W, C = ns.Workspace, ns.Controls
    C.LATER_MS = math.huge          -- the harness draws them with the page
    W.Open("player")
    stub.RunTimers()
    local win, kinds = W.Window(), {}
    for i = 1, #W.TabLabels("player") do
        W.SelectTab(i)
        local page = win.page
        local late, fold = 0, win.areaH
        for _, row in ipairs(page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if c and c.shown and not c.s then
                    late = late + 1
                    kinds[c.kind] = true
                    T.truthy(c.rowTop >= fold, "one in sight is drawn at once")
                end
            end
        end
        local was = places(page.rows)
        stub.RunTimers()
        T.isnil(page.child.pinnoLater, "none is left waiting")
        for _, row in ipairs(page.rows) do
            if row.section and row.section.frame:IsShown() then T.truthy(row.section.drawn, "every card is drawn") end
            for _, c in ipairs(row.controls or {}) do
                if c and c.shown then T.truthy(c.s, "every control is drawn") end
            end
        end
        T.eq(places(page.rows), was, "and none has moved")

        -- Laid out again whole, it is the same page.

        win.turn = nil
        W.Layout()
        T.eq(places(page.rows), was, "a whole layout agrees")
        if late > 0 then kinds.any = true end
    end
    for _, kind in ipairs({ "any", "slider", "check", "dropdown", "swatch" }) do T.truthy(kinds[kind], kind .. " was drawn later") end
end)

T.test("page cards: a row scrolled to is drawn before those above it", function()
    local _, ns = stub.LoadPlugin({ module = true })
    stub.FireEvent("PLAYER_LOGIN")
    local W, C = ns.Workspace, ns.Controls
    W.Open("player")
    stub.RunTimers()
    C.LATER_MS = -1
    local win = W.Window()
    W.SelectTab(4)
    local first, last
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.shown and not c.s then
                if not first or c.rowTop < first.rowTop then first = c end
                if not last or c.rowTop > last.rowTop then last = c end
            end
        end
    end
    T.truthy(first and last and last.rowTop > first.rowTop + win.areaH, "a page long enough")
    win.scroll:SetVerticalScroll((last.rowTop + last.rowH - win.areaH) * ns.Geometry.Px(win.page.child, 1))
    stub.RunTimersOnce()
    T.truthy(last.s, "the one in sight is drawn")
    T.isnil(first.s, "the one far above waits")
end)
