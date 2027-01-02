local stub = require("stub")
local A = require("all_settings")
local S = require("settings_sweep")
local sweep, controls = S.sweep, S.controls

-- What a player found wrong in the previews of version 14, looked for on every page and section of this game.

T.test("faults: each page of a window shows that window, and enemy nameplates show PenUltimate UI's", function()
    local ns = A.load()
    local seen, WP, plates = {}, ns.WindowPreview, ns.WorkspacePlatePreview
    local shared = { [WP.Window] = "windows bags" }              -- the bags are the Windows page's sample
    sweep(ns, function(_, id, label, tab)
        if id == "windows" or id == "bags" or id == "character" or id == "npc" or id == "auction" or id == "questjournal" then
            local who = seen[tab.specimen]
            if who and who ~= id then T.truthy(shared[tab.specimen] and shared[tab.specimen]:find(id, 1, true), id .. " / " .. label .. " shows the sample of " .. who) end
            seen[tab.specimen] = who or id
        elseif id == "plates" and tab.id ~= "friendly" then
            T.eq(tab.specimen, plates.Draw[tab.id], label .. ": PenUltimate UI's own plate")
            for _, d in ipairs(plates.View(tab.id).plates) do T.truthy(d.skin and d.skin.on, label .. ": in its look") end
        end
    end)
    T.truthy(seen[WP.Of.character] == "character", "the character window")
end)

-- Settings whose change Daylight UI itself draws a frame later, with why.
local LATER = {}

T.test("faults: a change shows in the preview in the same frame", function()
    local ns = A.load()
    local WPv, draws = ns.WorkspacePreview, 0
    local begin = WPv.FitBegin
    WPv.FitBegin = function(...) draws = draws + 1; return begin(...) end
    local n, late = 0, {}
    sweep(ns, function(win, id, label, tab)
        local tried = 0
        for _, c in ipairs(controls(win)) do
            local o = c.o
            if tried < 3 and tab.specimen and c.shown and c.kind == "check" and o.set and not (o.disabled and o.disabled()) then
                tried, n = tried + 1, n + 1
                local was = o.get()
                draws = 0
                ns.Controls.Set(c, not was)
                local name = type(o.label) == "function" and o.label() or o.label
                if draws == 0 and not LATER[name] then late[#late + 1] = id .. " / " .. label .. ": " .. tostring(name) end
                ns.Controls.Set(c, was)
                stub.RunTimers()
            end
        end
    end)
    T.truthy(n > 100, n .. " settings")
    T.eq(table.concat(late, "\n"), "", "drawn later")
end)

T.test("faults: a color preset shows in the preview before the rest of PenUltimate UI is drawn", function()
    local ns = A.load()
    ns.Workspace.Open("general")
    for i, label in ipairs(ns.Workspace.TabLabels("general")) do if label == "Colors" then ns.Workspace.SelectTab(i) end end
    stub.RunTimers()
    local order, all, begin = {}, ns.ApplyAll, ns.WorkspacePreview.FitBegin
    ns.ApplyAll = function(...) order[#order + 1] = "rest"; return all(...) end
    ns.WorkspacePreview.FitBegin = function(...) if order[#order] ~= "preview" then order[#order + 1] = "preview" end return begin(...) end
    ns.Palette.Choose("dark")
    T.eq(table.concat(order, " "), "preview", "the preview at once")
    stub.RunTimers()
    T.eq(order[2], "rest", "the rest on the next frame")
end)
