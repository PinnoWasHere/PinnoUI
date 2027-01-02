-- Daylight UI's own settings on PenUltimate UI's pages (docs/tasks/all-settings.yaml): its cards, drawn with PenUltimate UI's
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

-- The switches of an item's icon in the bags that the bank and the bank and alts window have too, by path under each of those.
Theirs.ICONS = { "greyPoor", "redUnusable", "showBind", "showSet", "showLevel", "showJunk" }
Theirs.BANKS = { "bank", "viewer" }

-- What PenUltimate UI's pages leave to Daylight UI's own options (DECISIONS D42), by scope: patterns of the setting's path. A window takes its look
-- from Global appearance and its switch from the Windows page, and the bank and the alts' items take the bags' icon switches.
-- A plate's name has PenUltimate UI's size for each set, and the other plates' width and height are every plate's.
local LEFT = { Character = { "^colors%.", "^glow$", "^gradient$", "^zebra$", "^footColors$" }, Skins = { "^windows%." }, Bags = {},
    Nameplates = { "^target%.nameSize$", "^others%.width$", "^others%.height$" } }
for _, scope in ipairs({ "Achievements", "AuctionHouse", "Bags", "Book", "Character", "GroupFinder", "Guild", "Inspect", "Legacy", "Mailbox", "NPC",
    "Professions", "Skins", "Social", "Tooltip" }) do
    LEFT[scope] = LEFT[scope] or {}
    table.insert(LEFT[scope], "^frameStyle%.")
end
for _, key in ipairs(Theirs.ICONS) do
    for _, window in ipairs(Theirs.BANKS) do table.insert(LEFT.Bags, "^" .. window .. "%." .. key .. "$") end
end

-- Whether no page of PenUltimate UI's has the setting at path of scope.
function Theirs.Left(scope, path)
    for _, pattern in ipairs(LEFT[scope] or {}) do if path:find(pattern) then return true end end
    return false
end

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
        local label = (Rows.Read(row) or {}).label
        return Controls.Host(parent, { label = label, titled = label ~= card.title, hidden = function() return (Rows.Read(row) or {}).hidden end,
            build = function(frame)
                followClicks()
                Rows.Build(row, frame)
            end, fit = function(frame) return Rows.Fit(row, frame) end })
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

local function gradient(row)
    local label = Daylight.Rows.Read(row).label
    local lo, hi = Workspace.GradientEnd(row, "lo", label .. ", dark end"), Workspace.GradientEnd(row, "hi", label .. ", light end")
    return function(parent) return lo(parent), hi(parent) end
end

-- The maker of the row's control, or controls, for a row of a card, by the row's type.
Theirs.KINDS = { toggle = Workspace.Row, slider = Workspace.Row, dropdown = Workspace.Row, color = Workspace.Row, button = button, custom = drawn,
    text = words, gradient = gradient }

local function named(id, name, tab)
    local out = {}
    for _, card in ipairs(Daylight.Rows.Cards(id) or {}) do
        if (not tab or tab == card.tab) and (name == card.name or name == Theirs.REST and not Theirs.placed[id][card.name]) then out[#out + 1] = card end
    end
    return out
end

local function add(rows, parent, card, entry, apart)
    local controls = {}
    for _, row in ipairs(card.rows) do
        local make, scope, path = Theirs.KINDS[row.item.type], Daylight.Rows.Setting(row)
        local out = path and (Workspace.Presented[scope .. "." .. path] or Theirs.Left(scope, path)) or entry.without and entry.without[row.item.label]
            or entry.only and not entry.only[row.item.key]
        row.shown, row.as, row.done, row.label = entry.shown, entry.as, entry.done, entry.labels and entry.labels[row.item.key]
        if make and not out then
            local after = entry.apart and entry.apart[row.item.label]
            if after then
                local own = { title = (Daylight.Rows.Read(row) or {}).label, rows = { row } }
                apart[#apart + 1] = { after = after, { section = Controls.Section(parent, { title = own.title }) }, { controls = { make(row, own)(parent) } } }
            else
                for _, c in ipairs({ make(row, card)(parent) }) do controls[#controls + 1] = c end
            end
        end
        for _, own in ipairs(entry.after and entry.after(row) or {}) do controls[#controls + 1] = own(parent) end
    end
    if controls[1] then
        local note = entry.notes and entry.notes[card.name] or card.note
        rows[#rows + 1] = { section = Controls.Section(parent, { title = entry.titles and entry.titles[card.name] or card.title, note = note }) }
        rows[#rows + 1] = { controls = controls }
    end
    for i = #apart, 1, -1 do
        if apart[i].after == card.name then
            for _, row in ipairs(table.remove(apart, i)) do rows[#rows + 1] = row end
        end
    end
end

-- A section's rows (Workspace.AddModule): own(page), PenUltimate UI's own rows or nil for none, then cards, a list of { page id,
-- the names of its cards in English }. An entry's shown(row) false hides that row, without has the labels of the rows it leaves out,
-- only the keys of the ones it takes, the rest of their cards staying free for another section, notes, by a card's name, the note it has here
-- in place of Daylight UI's, titles, by a card's name too, its title here (a text or a function), quiet that a page Daylight UI hides now is not named, and labels, by key, a row's name here where PenUltimate UI has a row of the same name.
-- apart has, by a row's label, the name of the card after which that row stands in a card of its own. With tab an entry takes only the
-- cards Daylight UI has on that tab of its page. after(row) gives the makers of PenUltimate UI's own controls that come after that row, or nil. as(row) gives settings that decide whether a row shows and rests (Daylight.Rows). done() runs
-- once a row of it saved a change.
function Theirs.Rows(own, cards)
    for _, entry in ipairs(cards) do
        local at = Theirs.placed[entry[1]] or {}
        Theirs.placed[entry[1]] = at
        for i = 2, entry.only and 1 or #entry do at[entry[i]] = true end
    end
    return function(page)
        local rows, parent = own and own(page) or {}, page.child
        for _, entry in ipairs(cards) do
            local why = not own and not entry.quiet and Daylight.PageMissing(entry[1])
            if why then rows[#rows + 1] = { note = Controls.Note(parent, { text = why }) } end
            local apart = {}
            for i = 2, #entry do
                for _, card in ipairs(named(entry[1], entry[i], entry.tab)) do add(rows, parent, card, entry, apart) end
            end
        end
        return rows
    end
end

Workspace.PlaceTheirs(Theirs.Rows)

-- == Previews ==

-- A sample's draw and height functions. make(root) gives lay(), which lays the sample out under root and answers its width and
-- height in root's units, or nil. A page's first visit makes it and lays it out on frames of their own. scale() is what it is
-- drawn at beside General's; tall is its height before it is first drawn.
-- The third answer is whole(add), for the sample as one part (WorkspaceReveal.lua).
function Theirs.Preview(movers, scale, tall, make)
    local WPv = ns.WorkspacePreview
    local stage, root, lay = WPv.NewStage(movers, true), nil, nil
    local function ready()
        if not root then
            root = CreateFrame("Frame", nil, stage.frame)
            root:SetPoint("TOPLEFT", stage.frame, "TOPLEFT")
        end
        root:SetScale(scale())
        lay = lay or make(root)
    end
    local function draw()
        ready()
        local w, h
        if lay then w, h = lay() end
        if not w then return false end
        root:SetSize(w, h)
        local px = Geometry.Px(root, 1)
        return math.ceil(w / px), math.ceil(h / px)
    end
    local function specimen(frame) stage.Draw(frame, draw) end
    Workspace.BuildsWith(specimen, function(frame)
        if root then return false end
        stage.Show(frame)
        stage.At(ready)
        return true
    end)
    return specimen, function(s)
        return WPv.Tall(math.floor(tall * scale() / Geometry.Px(UIParent, 1) + 0.5), 5, s)
    end, function(add) add(root) end
end

-- The same for the sample Daylight UI draws over page id's settings, tall high at most, and width wide (nil: as it comes).
function Theirs.Sample(id, tall, width)
    return Theirs.Preview({}, function() return 1 end, tall, function(root)
        local frame, lay = Daylight.Rows.Sample(id, root, width, tall)
        if frame then frame:SetPoint("TOPLEFT", root, "TOPLEFT") end
        if not lay then return nil end
        local w, h
        return function()

            -- A held slider of PenUltimate UI's own moves nothing of Daylight UI's: its look repaints the sample itself, out of combat.

            if not (w and ns.Workspace.HeldKey()) or InCombatLockdown() then w, h = lay() end
            return w, h
        end
    end)
end
