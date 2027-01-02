local stub = require("stub")
local W = require("profiles_world")

-- The Profiles page (PenUltimateUI/Settings/WorkspaceProfiles.lua) and the title bar's shortcut, clicked as a player does.

local function open()
    local DUI, ns = W.load()
    ns.Workspace.Open("general")
    local win = ns.Workspace.Window()
    win.profile:GetScript("OnClick")(win.profile)
    T.eq(ns.Workspace.View().shown, "profiles", "the shortcut opens the page")
    return DUI, ns, win
end

local function each(win, fn)
    for _, row in ipairs(win.page.rows) do for _, c in ipairs(row.controls or {}) do if c and fn(c) then return c end end end
end
local function control(win, label)
    return each(win, function(c) return c.frame:IsShown() and (c.text and c.text.GetText and c.text:GetText() or c.o.label) == label end)
end
local function click(win, label)
    local c = control(win, label)
    T.truthy(c, "no button " .. label)
    c.hit:GetScript("OnClick")(c.hit)
end
local function choose(win, label, v) control(win, label).o.set(v) end
local function name(win, text) control(win, "Profile name").o.set(text) end
local function said(win)
    local out = {}
    for _, row in ipairs(win.page.rows) do if row.note then out[#out + 1] = row.note.text:GetText() end end
    return table.concat(out, "\n")
end
local function row(win, text)
    local list = each(win, function(c) return c.kind == "list" end)
    for _, l in ipairs(list.lines) do if l.hit:IsShown() and l.text:GetText() == text then return l end end
end
local function says(win, text) T.truthy(said(win):find(text, 1, true), text .. " in: " .. said(win)) end

T.test("profiles page: create, pick, rename, duplicate and delete by hand", function()
    local DUI, ns, win = open()
    T.isnil(ns.mod.db.profiles, "opening saves nothing")
    T.eq(win.profile.text:GetText(), "Profile: Default")
    says(win, "You are using Default.")
    T.falsy(control(win, "Use this profile"))
    T.eq(control(win, "Delete").o.disabled(), true)
    click(win, "Create")
    says(win, "Type a name")
    name(win, "Raid")
    click(win, "Create")
    says(win, "Created.")
    T.eq(row(win, "Raid").detail:GetText(), "Look only")
    T.eq(row(win, "Default").detail:GetText(), "Look only \194\183 In use")
    says(win, "Using Raid takes its look. A look carries colors, textures and fonts with their shadows. Every size, place, opacity and switch stays yours.")
    T.falsy(control(win, "Use its look only, this once"), "a look has no more to leave")
    choose(win, "The picked profile saves", "full")
    T.eq(row(win, "Raid").detail:GetText(), "Full setup")
    says(win, "Using Raid takes its full setup. It changes every setting, which modules are on and where PenUltimate UI's frames sit.")
    T.truthy(control(win, "Use its look only, this once"))
    name(win, "Twenty")
    click(win, "Rename")
    T.falsy(row(win, "Raid"))
    name(win, "Copy")
    click(win, "Duplicate")
    T.truthy(row(win, "Twenty") and row(win, "Copy"))

    -- Deleting asks first.
    click(win, "Delete")
    T.truthy(row(win, "Copy"), "not yet")
    T.truthy(ns.Controls.PopupShown())
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("profiles page: the search finds its controls, never a profile's name", function()
    local DUI, ns, win = open()
    ns.Profiles.Create("Zebra")
    local ix = ns.WorkspaceSearch.NewIndex(win.search.o.group)
    ix:Want(win.search.o.modules())
    ix:Step()
    local listed = { profiles = true }
    T.eq(#ix:Find("zebra", listed), 0)
    local found = {}
    for _, r in ipairs(ix:Find("profile", listed)) do found[r.label] = true end
    for _, l in ipairs({ "Profile name", "Create", "Rename", "Delete", "Your profiles" }) do
        T.truthy(found[l], l)
    end

    -- Reading the page's rows for the search leaves the page's own lines alone.
    name(win, "Default")
    click(win, "Create")
    says(win, "There is already a profile with that name.")
end)

T.test("profiles page: Use switches at once and asks for a reload; Go back shows from then on and says what it does", function()
    local DUI, ns, win = open()
    local asked = {}
    DUI.EditMode.AskReload = function(text) asked[#asked + 1] = text end
    T.falsy(control(win, "Go back"))
    T.falsy(said(win):find("Go back", 1, true))
    says(win, "Daylight UI's profile export. It carries PenUltimate UI's settings")
    name(win, "Raid")
    click(win, "Create")
    local fight = _G.InCombatLockdown
    _G.InCombatLockdown = function() return true end
    T.eq(control(win, "Use this profile").o.disabled(), true, "not in a fight")
    _G.InCombatLockdown = fight
    click(win, "Use this profile")
    T.eq(asked[1], "PenUltimate UI uses Raid after a reload. Reload now?")
    T.eq(ns.Workspace.IsOpen(), false, "PenUltimate UI is down, its window too")
    DUI, ns = W.reload(DUI)
    ns.Workspace.Open("profiles")
    win = ns.Workspace.Window()
    says(win, "You are using Raid. What you change is saved in it. Go back puts everything as it was just before your last switch, when you used Default. Raid keeps what you changed in it.")
    DUI.EditMode.AskReload = function(text) asked[#asked + 1] = text end
    click(win, "Go back")
    T.eq(asked[2], "PenUltimate UI uses Default after a reload. Reload now?")
    DUI, ns = W.reload(DUI)
    T.eq(ns.Profiles.Active(), "Default")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("profiles page: it says that a saved profile keeps its values when a default changes", function()
    local DUI, ns, win = open()
    says(win, "a new default in an update may not reach it")
end)
