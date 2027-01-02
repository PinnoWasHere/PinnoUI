local A = require("all_settings")

-- On PenUltimate UI's pages no row of Daylight UI's has the name of one of PenUltimate UI's (WorkspaceTheirs.lua, HeldRows.lua): two rows that read the
-- same do the same. Here with every PenUltimate UI part on.

local PARTS = { "meter", "threat", "chat", "xp", "party", "raid", "minimap", "buffs", "totems", "plates", "combo", "actionbars", "player",
    "target", "targettarget", "focus", "focustarget", "pet", "arena", "portraits", "windows", "tooltips", "druidBars" }

local PAGES = { "allunits", "player", "target", "party", "raid", "druidbars", "actionbars", "cooldowns", "plates", "personal", "procs", "combattext",
    "buffs", "general", "profiles", "life", "questtracker", "questjournal", "character", "bags", "npc", "auction", "windows", "chat", "minimap", "datatexts", "xp", "meters", "tooltips", "banners", "loot", "flight" }

-- Where one name in two sections is of two pieces, by Daylight UI's page and the row's name ("*": every one).
local APART = {
    ["UnitFrames.partyTarget"] = { ["*"] = "the party targets' own frames, in a section of their own" },
    ["InfoPanel.meter"] = { ["*"] = "the windows PenUltimate UI does not draw, in a section of their own" },
    ["Nameplates.bars"] = { ["Settings for"] = "which bar's animation, under its card's title" },
    ["Buffs.buffs"] = { ["Text outline"] = "the buff bar's; General's is every bar's" },
    ["appearance"] = { ["Glow color"] = "the border's, under its card's title; Cast bars has a cast's" },
    ["Buffs.debuffs"] = { ["Text outline"] = "the debuff bar's; General's is every bar's" },
}

T.test("all settings: a row has a name of its own beside PenUltimate UI's rows", function()
    local ns = A.load()
    for _, part in ipairs(PARTS) do ns.Daylight.SetOwn(part .. ".enabled", true) end
    local from, K = {}, ns.WorkspaceTheirs.KINDS
    for kind, make in pairs(K) do
        K[kind] = function(row, card)
            local maker = make(row, card)
            return function(parent)
                local c = maker(parent)
                from[c] = row.page.id
                return c
            end
        end
    end
    local twins, rows = {}, 0
    for _, id in ipairs(PAGES) do
        local mine, theirs = {}, {}
        ns.Workspace.Open(id)
        for i, tab in ipairs(ns.Workspace.TabLabels(id)) do
            ns.Workspace.SelectTab(i)
            for _, row in ipairs(ns.Workspace.Window().page.rows) do
                for _, c in ipairs(row.controls or {}) do
                    local name = type(c) == "table" and c.o and c.o.label
                    if type(name) == "function" then name = name() end
                    if type(name) == "string" and name ~= "" and not (c.o.hidden and c.o.hidden()) then
                        if from[c] then theirs[#theirs + 1] = { name = name, tab = tab, page = from[c] } else mine[name] = tab end
                    end
                end
            end
        end
        for _, t in ipairs(theirs) do
            rows = rows + 1
            local apart = APART[t.page]
            if mine[t.name] and not (apart and (apart["*"] or apart[t.name])) then
                twins[#twins + 1] = ("%s: %s, in %s and %s"):format(id, t.name, mine[t.name], t.tab)
            end
        end
    end
    table.sort(twins)
    T.eq(table.concat(twins, "\n"), "")
    T.truthy(rows > 300, "rows: " .. rows)
end)

T.test("all settings: a bar's look rows show where they do something", function()
    local ns, DUI = A.load()
    local function shown(label)
        for _, card in ipairs(ns.Daylight.Rows.Cards("ActionBars.bars")) do
            for _, row in ipairs(card.name == "Look" and card.rows or {}) do
                if row.item.label == label then return not ns.Daylight.Rows.Read(row).hidden end
            end
        end
    end
    local function pick(bar)
        for _, group in ipairs(DUI.Options.GetPage("ActionBars.bars").groups) do
            for _, item in ipairs(group.items) do if item.label == "Settings for" then item.set(bar) end end
        end
    end
    T.truthy(shown("Border thickness") and shown("Corners"), "PenUltimate UI's look off")
    ns.Daylight.SetOwn("actionbars.enabled", true)
    ns.Daylight.SetOwn("actionbars.style", "lean")
    T.falsy(shown("Border thickness"))
    T.falsy(shown("Button shape"))
    T.truthy(shown("Icon zoom"), "PenUltimate UI's keys take it")
    pick("bar5")
    T.falsy(shown("Border thickness"), "PenUltimate UI's keys are over each bar's own look")
    ns.Daylight.SetOwn("actionbars.style", "plain")
    T.falsy(shown("Border thickness"), "the plain border is over each bar's own too")
    pick("all")
    T.falsy(shown("Border thickness"), "all bars have PenUltimate UI's")
end)
