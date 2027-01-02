local stub = require("stub")

-- Find a setting (PenUltimateUI/Settings/WorkspaceSearch.lua): what the player does after an early Enter calls it off,
-- and a fight's end reads the tooltips again (docs/tasks/p3-settings-search.yaml, fix2).

local function open(more)
    local _, ns = stub.LoadPlugin({ module = true, infopanel = more })
    ns.Workspace.Open("general")
    local win = ns.Workspace.Window()
    return ns, win, win.search
end

local function frames(S, n)
    for i = 1, n do
        local fn = S.driver:GetScript("OnUpdate")
        if not fn then return i - 1 end
        fn(S.driver, 1 / 60)
    end
    return n
end

local function enter(S) S.edit:GetScript("OnEnterPressed")(S.edit) end

T.test("search fix 2: a result held down calls a pending Enter off, and the release opens that result", function()
    local _, win, S = open()
    S.edit:SetFocus()
    S.edit:SetText("bloom")
    for _ = 1, 3000 do
        if S.results[2] then break end
        frames(S, 1)
    end
    T.truthy(S.results[2] and S.index:Busy(), "fixture: results while the pages are still read")

    -- An Enter still waiting, whatever it waits for.

    S.edit:ClearFocus()
    S.entered = true
    local b = S.slots[2]
    local row = b.row
    b:GetScript("OnMouseDown")(b, "LeftButton")
    frames(S, 3000)
    T.eq(win.shown, "general", "nothing opens under the held button")
    b:GetScript("OnClick")(b, "LeftButton")
    T.eq(win.shown, row.place.id)
    T.eq(win.tab, row.place.tab)
end)

T.test("search fix 2: going back to the field calls a pending Enter off, with no result yet too", function()
    local _, win, S = open()
    S.edit:SetFocus()
    S.edit:SetText("target bloom softness")
    enter(S)
    T.truthy(S.entered and not S.results[1], "fixture: pending, nothing found yet")
    S.edit:SetFocus()
    S.edit:GetScript("OnArrowPressed")(S.edit, "DOWN")
    frames(S, 3000)
    T.eq(win.shown, "general")
    T.truthy(S.on and S.results[1], "the results are there to pick from")
    enter(S)
    T.eq(win.shown, "target", "and Enter opens one")
end)

T.test("search fix 2: a fight's end while the field is used reads the tooltips again", function()
    local ns, _, S = open(true)
    stub.EnterCombat()
    S.edit:SetFocus()
    S.edit:SetText("mouse wheel")
    frames(S, 3000)
    local function scale()
        for _, row in ipairs(S.results) do
            if row.label == "Scale" and row.place.id == "minimap" then return row end
        end
    end
    T.falsy(scale(), "fixture: disabled in a fight, its tooltip does not show")
    stub.LeaveCombat()
    frames(S, 3000)
    T.truthy(scale(), "found by its tooltip after the fight, the field untouched")
    T.truthy(S.edit:HasFocus(), "the keyboard stays with the player")
    ns.Workspace.Close()
    T.falsy(S.watch:IsEventRegistered("PLAYER_REGEN_ENABLED"), "nothing is heard with Settings closed")
end)
