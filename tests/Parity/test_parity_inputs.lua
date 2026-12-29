local U = require("unit_parity")
local P = require("parity")
local stub = require("stub")

-- What the preview column's inputs change, and what the player reads under a preview that cannot
-- draw something (D17).

T.test("parity: Full, Combat, Low, Hit and Heal, for a player of each class", function()
    for _, class in ipairs(U.CLASSES) do U.clean(U.inputs(class), class) end
end)

T.test("parity: the Combo points section draws the points a live row has, on any class, form or place", function()
    for state, d in pairs(U.points()) do T.eq(#d, 0, state .. ":\n" .. P.Text(d, 12)) end
end)

T.test("parity: a hand turned on with the page open stands where the sample has it", function()
    for _, look in ipairs({ "lanes", "joined" }) do
        local w = U.load()
        w:key("player", "swing.look", look)
        for _, hand in ipairs({ "main", "off", "ranged" }) do w:key("player", "swing." .. hand, false) end
        w:open("player", "Swing timer")
        w.found, w.count = {}, 0
        for _, label in ipairs({ "Main hand", "Off hand", "Ranged" }) do
            w:put("player", "Swing timer", label, true)
            w:swings() -- a live hand shows from its next swing
            w.count = w.count + 1
            local d = w:diff("player")
            if #d > 0 then w.found[#w.found + 1] = { at = look .. ", " .. label .. " on", d = d } end
        end
        U.clean(w, look)
    end
end)

T.test("parity: a queued attack covers the hands until the next change, whatever setting it is", function()
    for _, look in ipairs({ "joined", "lanes" }) do
        local w = U.load({ class = "WARRIOR" })
        w:key("player", "swing.look", look)
        w.found, w.count = {}, 0
        local function check(at)
            w:open("player", "Swing timer")
            w.count = w.count + 1
            local d = w:diff("player")
            if #d > 0 then w.found[#w.found + 1] = { at = look .. ", " .. at, d = d } end
        end
        for i, change in ipairs({
            { "Spell cost", function() w:put("player", "Content", "Spell cost", false) end },
            { "Opacity", function() w:put("player", "Visibility", "Opacity", 60) end },
            { "a fade", function() w:put("player", "Visibility", "Visible", "combat") end },
            { "the Target's width", function() w:put("target", "Layout", "Width", 200) end },
            { "a General setting", function() w.DUI:Set("general", "softness", 0.4) end },
            { "Party's width", function() w:put("party", "General", "Width", 140) end },
        }) do
            w:put("player", "Swing timer", "Cleave", { 0.1 * i, 0.9, 0.2 })
            T.eq(w.queued, U.CLEAVE, "the live player queues Cleave")
            check("Cleave, before " .. change[1])
            change[2]()
            stub.RunTimers()
            check("after " .. change[1])
            T.eq(w.queued, nil, "and lets it go")
        end
        U.clean(w, look)
    end
end)

-- Some controls store without the page's binder: a bar's own color, and Raid's Copy from and Reset this size.
T.test("parity: a queued attack also ends with a change stored past the page's binder", function()
    local w = U.load({ class = "WARRIOR" })
    local ns = w.ns
    T.falsy(ns.IsOn("raid.enabled"), "fixture: raid is off, so its edits reach no live frame")
    w.found, w.count = {}, 0
    for i, change in ipairs({
        { "a bar's own color", function() ns.Player.Set("health.custom", { 0.1, 0.8, 0.3 }) end },
        { "a bar's color reset", function() ns.Player.Reset("health.custom") end },
        { "Raid's Copy from", function() w:put("raid", "General", "Copy from", 40) end },
        { "Raid's Reset this size", function()
            w:open("raid", "General")
            local reset
            for _, row in ipairs(ns.Workspace.Window().page.rows) do
                for _, c in ipairs(row.controls or {}) do
                    if c and c.kind == "action" then reset = c end
                end
            end
            T.truthy(reset, "fixture: the reset button")
            reset.o.run()
            reset.o.run()
        end },
    }) do
        w:put("player", "Swing timer", "Cleave", { 0.1 * i, 0.9, 0.2 })
        T.eq(ns.WorkspacePreview.LastEdit(), "swing.cleaveColor", "fixture: Cleave is the last change")
        change[2]()
        stub.RunTimers()
        w.touched = nil
        w:queue()
        w:open("player", "Swing timer")
        w.count = w.count + 1
        local d = w:diff("player")
        if #d > 0 then w.found[#w.found + 1] = { at = change[1], d = d } end
    end
    U.clean(w, "past the binder")
end)

-- A live frame that starts again takes its aura look from the settings of now.
T.test("parity: a dispel color changed while the frame is off shows on both once it is on again", function()
    for _, id in ipairs({ "player", "target" }) do
        local w = U.load()
        w:open(id, "Auras")
        T.eq(#w:diff(id), 0, "fixture: " .. id .. " alike before")
        w:close()
        w.ns.mod.db[id].enabled = false
        w:inst(id).Apply()
        w.DUI:Set("UnitFrames", "colors.dispelMagic", { 0.9, 0.1, 0.6 })
        stub.RunTimers()
        w.ns.mod.db[id].enabled = true
        w:inst(id).Apply()
        stub.RunTimers()
        w:open(id, "Auras")
        w:swings() -- a live hand shows from its next swing
        w.found, w.count = {}, 1
        local d = w:diff(id)
        if #d > 0 then w.found[1] = { at = "on again", d = d } end
        U.clean(w, id)
    end
end)

T.test("parity: a spell color picked in Daylight UI's window reaches a cast shown before, the page open or not", function()
    local w = U.load()
    w:open("player", "Cast bar")
    w.found, w.count = {}, 0
    for i, open in ipairs({ true, false }) do
        if not open then w:close() end
        w.DUI:Set("UnitFrames", "casts.spellColors", { { name = "Fire Blast", color = { 0.3 * i, 0.9, 0.1 } } })
        stub.RunTimers()
        if not open then w:open("player", "Cast bar") end
        w.count = w.count + 1
        local d = w:diff("player")
        if #d > 0 then w.found[#w.found + 1] = { at = open and "open" or "closed", d = d } end
    end
    U.clean(w, "spell color")
end)

T.test("parity: combo points at another opacity than the live row's differ", function()
    local w = U.load({ class = "ROGUE", combo = true })
    local I = w:open("target", "Combo points")
    w:diff("target")
    local live = U.pips(w:live("target"), 1)
    T.eq(#P.Match(live, U.pips(w:preview(I), 1)), 0, "alike at one opacity")
    w:put("target", "Visibility", "Opacity", 60)
    I = w:open("target", "Combo points")
    w:diff("target")
    local d = P.Match(live, U.pips(w:preview(I), 1))
    T.truthy(#live > 10 and #d >= #live, ("every piece of the points: %d of %d"):format(#d, #live))
end)

T.test("parity: what a preview cannot draw is said under it", function()
    local w = U.load()
    local told = {}
    for _, at in ipairs({ { "player" }, { "target" }, { "target", "Combo points" } }) do
        w:open(at[1], at[2])
        told[#told + 1] = w:told()
    end
    told = table.concat(told, "\n")
    for _, k in ipairs(U.KNOWN) do T.truthy(told:find(k.said, 1, true), k.name .. " is not said: " .. told) end
end)
