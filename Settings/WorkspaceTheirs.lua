-- Daylight UI's own settings on PinnoUI's pages (docs/tasks/all-settings.yaml): its cards, drawn with PinnoUI's
-- controls, each on the page of the thing it changes. A row reads and saves Daylight UI's setting, so both windows agree.

local _, ns = ...
if not ns.ready then return end

local Controls, Daylight, Geometry, Workspace = ns.Controls, ns.Daylight, ns.Geometry, ns.Workspace

local Theirs = {}
ns.WorkspaceTheirs = Theirs

-- page id -> the names of its cards a section has. Theirs.REST in a section takes the page's others, so one that comes with
-- an update of Daylight UI has a place too.
Theirs.placed = {}
Theirs.REST = "*"

local function button(row)
    local Rows = Daylight.Rows
    local function info() return Rows.Read(row) or {} end
    return function(parent)
        local i = info()
        local function desc() return info().desc end
        local c
        local function press()
            Rows.Press(row)
            Workspace.Refresh()
        end
        c = Controls.Action(parent, { label = i.label, text = i.text, desc = desc, reason = desc,
            hidden = function() return info().hidden end, disabled = function() return info().disabled ~= false end,
            run = function()
                if not row.item.confirm then return press() end
                Controls.Ask(c, info().text or i.label, press)
            end })
        return c
    end
end

-- Once a click is over, Daylight UI's own part has done what it does. It saves no setting for a pick in a list, so the page is
-- read again then.
local clicks
local function followClicks()
    if clicks then return end
    clicks = CreateFrame("Frame")
    clicks:RegisterEvent("GLOBAL_MOUSE_UP")
    clicks:SetScript("OnEvent", function()
        if Workspace.IsOpen() then C_Timer.After(0, Workspace.Refresh) end
    end)
end

local function drawn(row, card)
    local Rows = Daylight.Rows
    return function(parent)
        followClicks()
        local label = (Rows.Read(row) or {}).label
        return Controls.Host(parent, { label = label, titled = label ~= card.title, hidden = function() return (Rows.Read(row) or {}).hidden end,
            build = function(frame) Rows.Build(row, frame) end, fit = function(frame) return Rows.Fit(row, frame) end })
    end
end

-- A line of text stands only with another row of its card.
local function words(row, card)
    local Rows = Daylight.Rows
    local function alone()
        for _, other in ipairs(card.rows) do
            if other.item.type ~= "text" and (Rows.Read(other) or { hidden = true }).hidden ~= true then return false end
        end
        return true
    end
    local function text() return (Rows.Read(row) or {}).label or "" end
    return function(parent)
        local note
        return Controls.Host(parent, { hidden = function() return (Rows.Read(row) or { hidden = true }).hidden or alone() end,
            build = function(frame) note = Controls.Note(frame, { text = text() }) end,
            fit = function(frame, c)
                note:SetText(text())
                note.font = c.font
                return Geometry.Px(frame, note:Layout(0, 0, c.w, c.s))
            end })
    end
end

-- The control's maker for a row of a card, by the row's type.
Theirs.KINDS = { toggle = Workspace.Row, slider = Workspace.Row, dropdown = Workspace.Row, color = Workspace.Row, button = button, custom = drawn,
    text = words }

local function named(id, name)
    local out = {}
    for _, card in ipairs(Daylight.Rows.Cards(id) or {}) do
        if name == card.name or name == Theirs.REST and not Theirs.placed[id][card.name] then out[#out + 1] = card end
    end
    return out
end

local function add(rows, parent, card, entry)
    local controls = {}
    for _, row in ipairs(card.rows) do
        local make, scope, path = Theirs.KINDS[row.item.type], Daylight.Rows.Setting(row)
        local out = path and Workspace.Presented[scope .. "." .. path] or entry.without and entry.without[row.item.label]
        row.shown = entry.shown
        if make and not out then
            controls[#controls + 1] = make(row, card)(parent)
        end
    end
    if not controls[1] then return end
    local note = entry.notes and entry.notes[card.name] or card.note
    rows[#rows + 1] = { section = Controls.Section(parent, { title = card.title, note = note }) }
    rows[#rows + 1] = { controls = controls }
end

-- A section's rows (Workspace.AddModule): own(page), PinnoUI's own rows or nil for none, then cards, a list of { page id,
-- the names of its cards in English }. An entry's shown(row) false hides that row, without has the labels of the rows it leaves out,
-- and notes, by a card's name, the note it has here in place of Daylight UI's.
function Theirs.Rows(own, cards)
    for _, entry in ipairs(cards) do
        local at = Theirs.placed[entry[1]] or {}
        Theirs.placed[entry[1]] = at
        for i = 2, #entry do at[entry[i]] = true end
    end
    return function(page)
        local rows, parent = own and own(page) or {}, page.child
        for _, entry in ipairs(cards) do
            local why = not own and Daylight.PageMissing(entry[1])
            if why then rows[#rows + 1] = { note = Controls.Note(parent, { text = why }) } end
            for i = 2, #entry do
                for _, card in ipairs(named(entry[1], entry[i])) do add(rows, parent, card, entry) end
            end
        end
        return rows
    end
end
