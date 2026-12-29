local A = require("all_settings")
local HOME, OWN, HIDES, load, built, section = A.HOME, A.OWN, A.HIDES, A.load, A.built, A.section

-- Daylight UI's settings on PinnoUI's pages (PinnoUI/Settings/WorkspaceTheirs.lua; docs/tasks/all-settings.yaml), against the pages the
-- pinned Daylight UI registers.

for id, at in pairs(HOME) do
    T.test("all settings: " .. id .. ": each row is on PinnoUI's page once, hidden and at rest as it should be", function()
        local ns, DUI = load()
        local O, R = DUI.Options, ns.Daylight.Rows
        local times, controls = built(ns, at, id)
        local lacks, n = {}, 0
        for _, card in ipairs(R.Cards(id)) do
            for _, row in ipairs(card.rows) do
                local scope, path = R.Setting(row)
                local label = tostring(O.Label(row.item))
                local own = path and ns.Workspace.Presented[scope .. "." .. path] or OWN[id] and OWN[id][label]
                local made = times[row.item] or 0
                if made ~= (own and 0 or 1) then lacks[#lacks + 1] = card.name .. " / " .. label .. ": " .. made end
                local c = controls[row.item]
                if c then
                    n = n + 1
                    local info = R.Read(row)
                    if not info then
                        lacks[#lacks + 1] = card.name .. " / " .. label .. ": cannot be read"
                    elseif row.item.type ~= "text" and c.o.hidden() ~= (info.hidden == true or (HIDES[id] or {})[label] ~= nil) then
                        lacks[#lacks + 1] = card.name .. " / " .. label .. ": hidden " .. tostring(info.hidden)
                    end
                end
            end
        end
        T.eq(table.concat(lacks, "\n"), "")
        T.truthy(n > 0, "rows")
        T.eq(ns.WorkspaceNative.CARDS[at], nil, at .. " sends the player nowhere")
    end)
end

T.test("all settings: a change saves Daylight UI's own setting, its window's change shows, and the mark resets it", function()
    local ns, DUI = load()
    local c = section(ns, "chat", "history")
    local kept = c["Messages kept"]
    T.eq(kept.o.get(), 100)
    kept.o.set(200)
    T.eq(DUI:Get("Chat", "historyLines"), 200)
    DUI:Set("Chat", "historyLines", 150)
    T.eq(kept.o.get(), 150)
    T.falsy(kept.o.reset.isDefault())
    kept.o.reset.run()
    T.eq(DUI:Get("Chat", "historyLines"), 100)

    -- The undo puts back exactly what was saved.

    local undo = kept.o.keep()
    kept.o.set(300)
    T.truthy(undo.undo())
    T.eq(DUI:Get("Chat", "historyLines"), 100)

    c["Keep chat after reload"].o.set(false)
    T.truthy(kept.o.disabled(), "it rests as it does in Daylight UI's window")
    kept.o.set(250)
    T.eq(DUI:Get("Chat", "historyLines"), 100, "and takes no change then")

    local c2 = section(ns, "chat", "history")
    c2["Bubble background"].o.set(50)
    T.near(DUI:Get("Chat", "bubbleAlpha"), 0.5, 1e-6, "a percent")
end)

T.test("all settings: the landing welcome's scale saves before the first landing of a session", function()
    local ns, DUI = load()
    T.isnil(_G.DaylightUIFlightWelcome, "Daylight UI has not made it")
    local c = section(ns, "flight", "timer")["Landing welcome scale"]
    c.o.set(1.5)
    T.near(DUI.Movers.PieceScale("qol.welcome"), 1.5, 1e-6)
    T.near(c.o.get(), 1.5, 1e-6)
    T.falsy(_G.DaylightUIFlightWelcome:IsShown(), "and it stays out of sight")
end)

T.test("all settings: a message color is the game's own", function()
    local ns = load()
    local got
    ChatTypeInfo = ChatTypeInfo or {}
    ChatTypeInfo.GUILD = { r = 0.25, g = 1, b = 0.25 }
    ChangeChatColor = function(kind, r, g, b) got = { kind, r, g, b } end
    local guild = section(ns, "chat", "colors")["Guild color"]
    T.near(guild.o.get()[1], 0.25, 1e-6)
    guild.o.set({ 0.5, 0.6, 0.7 })
    T.eq(got[1], "GUILD")
    T.near(got[4], 0.7, 1e-6)
end)

T.test("all settings: a list Daylight UI draws works in PinnoUI's window, and the page grows with it", function()
    local ns, DUI = load()
    local words = section(ns, "chat", "filters")["Words and phrases to hide"]
    T.eq(words.kind, "host")
    local before = words.fit
    words.body.input:SetText("wts boost")
    words.body.add:GetScript("OnClick")(words.body.add)
    words.body.input:SetText("cheap gold")
    words.body.add:GetScript("OnClick")(words.body.add)
    T.eq(DUI:Get("Chat", "spamWords"), "wts boost\ncheap gold")
    T.eq(words.body.lines[2].text:GetText(), "cheap gold")
    T.truthy(words.fit > before, "laid out again at its new height")
end)

T.test("all settings: a button does what it does in Daylight UI's window, at rest nothing", function()
    local ns, DUI = load()
    local c = section(ns, "chat", "whispers")
    local asked
    DUI.Widgets.Prompt = function(title) asked = title end
    local away = c["Away message text"]
    T.eq(away.text:GetText(), "Edit")
    T.eq(away.label:GetText(), "Away message text")
    away.hit:GetScript("OnClick")(away.hit)
    T.eq(asked, nil)
    c["Away message"].o.set(true)
    away.hit:GetScript("OnClick")(away.hit)
    T.eq(asked, "Away message")
end)

T.test("all settings: a row that does nothing while PinnoUI draws its part is not shown", function()
    local ns = load()
    local top = section(ns, "chat", "appearance")["Accent line on top"]
    local state = "untaken"
    ns.ChatPanel.State = function() return state end
    T.falsy(top.o.hidden())
    state = "taken"
    T.truthy(top.o.hidden())
end)

T.test("all settings: a row PinnoUI holds is not shown", function()
    local ns = load()
    local row
    for _, card in ipairs(ns.Daylight.Rows.Cards("Chat.chat")) do
        for _, r in ipairs(card.rows) do if r.item.key == "boxInputAt" then row = r end end
    end
    T.falsy(ns.Daylight.Rows.Read(row).hidden)
    T.truthy(ns.Daylight.Chat.Hold("boxInputAt", "below"))
    T.truthy(ns.Daylight.Rows.Read(row).hidden)
end)

T.test("all settings: search finds a moved setting on its page", function()
    local ns = load()
    ns.Workspace.Open("general")
    local S = ns.Workspace.Window().search
    S.edit:SetFocus()
    S.edit:SetText("whisper tile size")
    for _ = 1, 3000 do
        local step = S.driver:GetScript("OnUpdate")
        if not step then break end
        step(S.driver, 1 / 60)
    end
    T.eq(S.results[1].label, "Whisper tile size")
    T.eq(ns.WorkspaceSearch.Where(S.results[1]), "Chat / Whispers")
end)

T.test("all settings: a fight summary window is made, named, set and removed on PinnoUI's meters page", function()
    local ns, DUI = load()
    local M = ns.Daylight.Meter
    local function page() return section(ns, "meters", "more") end
    local had = #M.Windows()
    page()["New window"].o.run()
    T.eq(#M.Windows(), had + 1)
    local id = M.Picked()
    local made
    for _, w in ipairs(M.Windows()) do if w.id == id then made = w end end
    T.eq(made.kind, "summary", "and it is the one picked")
    page()["Window name"].o.set("Raid night")
    T.eq(ns.WorkspaceMeter.WindowName(id), "Raid night")
    local shown = page()["Show this window"]
    T.falsy(shown.o.hidden())
    shown.o.set(false)
    T.eq(M.Setting(id, "enabled"), false, "the rows are for that window")
end)

T.test("all settings: a button Daylight UI asks twice for asks before it runs", function()
    local ns = load()
    local asked, ran
    ns.Controls.Menu = function(_, o) asked = o end
    ns.Daylight.Rows.Press = function(row) ran = row.item.label end
    local clear = section(ns, "loot", "feed")["Clear the loot log"]
    clear.o.run()
    T.isnil(ran, "one click does nothing yet")
    asked.set("no")
    T.isnil(ran, "nor does Cancel")
    asked.set(asked.choices()[1][1])
    T.eq(ran, "Clear the loot log")
end)
