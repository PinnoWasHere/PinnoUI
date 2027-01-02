-- The Profiles page (docs/tasks/p3-settings-profiles.yaml; 059-J profileUI): the list, what a switch changes,
-- the way back from the last switch, and the profile's name and what it saves. Profiles.lua does the work; opening the
-- page saves nothing. The names in the list are not settings, so the search finds the page's controls alone.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Profiles, Render, Style, Layout, Geometry = ns.Workspace, ns.Controls, ns.Profiles, ns.Render,
    ns.Style, ns.Layout, ns.Geometry

local page = { name = "", kind = "look" }     -- what is picked, typed and said; never saved
local notes = {}                              -- the page's changing lines, by card

local KINDS = function() return { { "look", "Look only" }, { "full", "Full setup" } } end
local KIND = { look = "Look only", full = "Full setup" }

local KEPT = "Look only: colors, textures and fonts. Full setup: every setting, which modules are on and where PenUltimate UI's frames sit."

local HOW = "Type a name, then create, duplicate or rename."

-- The picked profile as the list has it (the one in use until another is picked), the one in use, and the list.
local function read()
    local list = Profiles.List()
    local picked, active
    for _, p in ipairs(list) do
        if p.active then active = p end
        if p.id == page.picked then picked = p end
    end
    return picked or active, active, list
end

local LOOK = "A look carries colors, textures and fonts with their shadows. Every size, place, opacity and switch stays yours."
local FULL = "It changes every setting, which modules are on and where PenUltimate UI's frames sit."
local RELOAD = "PenUltimate UI goes off, switches at once and asks for a reload."

-- What the list's card says under it.
local function status()
    if page.failed then return page.failed end
    local p, active = read()
    if not p then return "" end
    local says
    if p ~= active then
        says = "Using " .. p.name .. (p.kind == "full" and " takes its full setup. " .. FULL or " takes its look. " .. LOOK) .. " " .. RELOAD
    elseif p.once then
        says = "You are using the look of " .. p.name .. " alone. Its own sizes, places and switches wait for the next time, so what you change of those now is not saved in it."
    else
        says = "You are using " .. p.name .. ". What you change is saved in it."
    end
    local back = Profiles.BackSays()
    return back and says .. " " .. back or says
end

local function lines()
    for card, note in pairs(notes) do
        note:SetText(card == "list" and status() or page.said or HOW)
    end
end

local function changed()
    page.held = nil
    lines()
    Workspace.Layout()
end

-- Runs an edit: what it could not do is said, else says.
local function run(says, ok, why)
    page.failed = nil
    page.said = ok and says or why
    changed()
    return ok
end

local function pick(id)
    page.picked = id
    page.said, page.failed = nil, nil
    changed()
end

local function typed() return (page.name:gsub("^%s+", ""):gsub("%s+$", "")) end

-- A switch closes this window, so one that failed after that is said in chat too.
local function switched(ok, why)
    page.said, page.failed = nil, why
    if ok then page.picked = nil elseif Workspace.IsOpen() then changed() elseif why then ns.Say(why, "warn") end
end

local function inUse() local p = read() return p == nil or p.active end

-- A button, hidden while o.hidden() holds.
local function action(parent, o)
    local c = Controls.Action(parent, { label = o.label, primary = o.primary, desc = o.desc, disabled = o.disabled,
        reason = o.reason, run = o.run })
    c.o.hidden = o.hidden
    c.o.label = type(o.label) == "string" and o.label or nil
    return c
end

local function list(parent)
    return Controls.List(parent, { label = "Your profiles", get = function() local p = read() return p and p.id end, set = pick,
        items = function()
            local _, _, all = read()
            local out = {}
            for i, p in ipairs(all) do
                out[i] = { p.id, p.name, KIND[p.kind], p.active and "In use" or nil }
            end
            return out
        end })
end

local function fighting() return InCombatLockdown() end
local function after() return "You can switch profiles after the fight." end

local function use(parent)
    return action(parent, { label = "Use this profile", primary = true, hidden = inUse, disabled = fighting, reason = after,
        desc = RELOAD, run = function() switched(Profiles.Use(read().id)) end })
end

local function lookAlone(parent)
    return action(parent, { label = "Use its look only, this once", disabled = fighting, reason = after,
        hidden = function() return inUse() or read().kind ~= "full" end,
        desc = LOOK .. " The profile keeps its own for the next time. " .. RELOAD,
        run = function() switched(Profiles.Use(read().id, "look")) end })
end

local function goBack(parent)
    return action(parent, { label = "Go back", hidden = function() return not Profiles.HasBack() end, disabled = fighting, reason = after,
        desc = RELOAD .. " If this window does not open, type /puui back.", run = function() switched(Profiles.GoBack()) end })
end

local function name(parent)
    return Controls.Field(parent, { label = "Profile name", get = function() return page.name end,
        set = function(v) page.name = v end })
end

local function newKind(parent)
    return Controls.Dropdown(parent, { label = "A new profile saves", choices = KINDS, get = function() return page.kind end,
        set = function(v) page.kind = v end,
        desc = KEPT })
end

local function made(ok, id, said)
    if ok then page.picked, page.name = id, "" end
    run(said, ok, id)
end

local function create(parent)
    return action(parent, { label = "Create", primary = true, desc = "A new profile with PenUltimate UI's default look, and the modules and places of now. You keep using the one you are on.",
        run = function()
            local ok, id = Profiles.Create(typed(), page.kind)
            made(ok, id, "Created. Use it from the list.")
        end })
end

local function duplicate(parent)
    return action(parent, { label = "Duplicate", desc = "A copy of the picked profile under the name above.",
        run = function()
            local ok, id = Profiles.Copy(read().id, typed())
            made(ok, id, "Duplicated. You still use the profile you were on.")
        end })
end

local function rename(parent)
    return action(parent, { label = "Rename", desc = "Gives the picked profile the name above.",
        run = function()
            local id = read().id
            local ok, why = Profiles.Rename(id, typed())
            made(ok, ok and id or why, "Renamed.")
        end })
end

local function saves(parent)
    return Controls.Dropdown(parent, { label = "The picked profile saves", choices = KINDS,
        get = function() local p = read() return p and p.kind or "look" end,
        set = function(v) run(v == "full" and "It saves the full setup now." or "It saves its look only now.",
            Profiles.SetKind(read().id, v)) end,
        desc = KEPT })
end

local function delete(parent)
    local c
    local function kept() return not (Profiles.CanDelete(read() and read().id)) end
    c = action(parent, { label = "Delete", disabled = kept,
        reason = function() return (select(2, Profiles.CanDelete(read() and read().id))) end,
        run = function()
            local gone = read()
            Controls.Menu(c.frame, { hit = c.hit, x = c.rect and c.rect.x or 0, y = c.rect and (c.rect.y + c.rect.h) or 0,
                w = c.rect and c.rect.w or 160, s = c.s, font = c.font,
                choices = function() return { { "yes", "Delete " .. gone.name .. " for good" }, { "no", "Keep it" } } end,
                set = function(v)
                    if v ~= "yes" then return end
                    page.picked = nil
                    run("Deleted.", Profiles.Delete(gone.id))
                end })
        end })
    return c
end

local ABOUT = {
    "These are PenUltimate UI's own profiles, kept inside the Daylight UI profile you use. Each Daylight UI profile has its own list.",
    "They never change Daylight UI's profiles or settings. Daylight UI's own profile page still switches, imports and resets everything at once, this list included.",
    LOOK .. " An opacity stays because one at 0 hides something.",
    "To share yours, use Daylight UI's profile export. It carries PenUltimate UI's settings, frame places and this list.",
    "A saved profile keeps the values it was saved with, so a new default in an update may not reach it.",
}

local function rows(at)
    local parent = at.child
    local function card(title) return { section = Controls.Section(parent, { title = title }) } end
    local function note(key)
        local n = Controls.Note(parent, { text = key == "list" and status() or HOW })

        -- The search reads this page's rows without making them (Controls.Describe).
        if n.SetText then notes[key] = n end
        return { note = n }
    end
    local function row(...)
        local out = {}
        for i, make in ipairs({ ... }) do out[i] = make(parent) end
        return { controls = out }
    end
    local out = {
        card("Your profiles"), row(list), note("list"), row(use, lookAlone, goBack),
        card("Manage profiles"), note("manage"), row(name, newKind), row(create, duplicate, rename), row(saves), row(delete),
        card("How these work"),
    }
    for _, line in ipairs(ABOUT) do out[#out + 1] = { note = Controls.Note(parent, { text = line }) } end
    return out
end

-- == The preview: what the picked profile holds (059-J renderPreview, Profiles) ==

local sheet

local function specimen(frame, w, _, s)
    if not sheet or sheet.parent ~= frame then
        local host = CreateFrame("Frame", nil, frame)
        sheet = { parent = frame, host = host, title = Render.Text(host, "GameFontHighlightLarge", Style.SHELL.text), lines = {} }
        sheet.title:SetWordWrap(false)
        sheet.title:SetJustifyH("LEFT")
        for i = 1, 2 do
            sheet.lines[i] = { Render.Text(host, "GameFontHighlightSmall", Style.SHELL.muted),
                Render.Text(host, "GameFontHighlightSmall", Style.SHELL.text) }
        end
    end

    -- The profiles can change with the page closed (Daylight UI's own import), so its lines are said again here.
    lines()
    local p = read()
    local host, T, name = sheet.host, ns.WorkspacePreview.TYPE, p and p.name or ""
    host:ClearAllPoints()
    host:SetAllPoints(frame)
    host:Show()
    if not page.held or p and page.held[1] ~= p.id then page.held = { p and p.id, p and Profiles.ModulesOn(p.id) } end
    local font, pad = Workspace.FRAME.font, Layout.Px(T.pad, s)
    local function px(n) return Geometry.Px(frame, n) end
    sheet.title:SetText(name)
    Render.Font(sheet.title, ns.Media.HeadingKey(), Layout.Px(T.title, s))
    sheet.title:ClearAllPoints()
    sheet.title:SetPoint("TOPLEFT", host, "TOPLEFT", px(pad), -px(pad))
    sheet.title:SetWidth(px(w - 2 * pad))
    local values = { { "Saves", p and KIND[p.kind] or "" },
        { "Modules on", p and p.kind == "full" and tostring(page.held[2]) or "Not in it" } }
    local y = pad + Layout.Px(T.title + T.gap * 2, s)
    for i, line in ipairs(sheet.lines) do
        for side, fs in ipairs(line) do
            fs:SetText(values[i][side])
            Render.Font(fs, font, Layout.Px(T.body, s))
            fs:ClearAllPoints()
            fs:SetPoint(side == 1 and "TOPLEFT" or "TOPRIGHT", host, side == 1 and "TOPLEFT" or "TOPRIGHT", px(side == 1 and pad or -pad), -px(y))
        end
        y = y + Layout.Px(T.body + T.gap, s)
    end
end

Workspace.AddModule({
    id = "profiles", label = "Profiles", subtitle = "Several looks to switch between",
    tabs = { { id = "profiles", label = "Profiles", specimen = specimen, preview = { note = "profiles",
            desc = "A profile never changes Daylight UI's settings." },
        rows = function(at)
            local out = rows(at)
            page.held = nil
            return out
        end },
        { id = "theirs", label = "Daylight UI profiles", rows = ns.WorkspaceTheirs.Rows(nil, { { "profiles", "This character", "Profiles", "Backups",
            "Ready-made", "Share", ns.WorkspaceTheirs.REST } }), specimen = specimen, preview = { note = "profiles" } } },
})
