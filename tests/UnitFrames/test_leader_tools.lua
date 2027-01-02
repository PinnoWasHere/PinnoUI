local stub = require("stub")
local W = require("raid_world")
local P = require("profiles_world")

-- Daylight UI's leader tools with PenUltimate UI's Party and Raid on (docs/tasks/leader-tools.yaml). Daylight UI's own
-- drawer, card and secure buttons run here.

local function settle()
    stub.RunTimers()
    stub.RunDrivers()
end

-- A roster update as the game sends it: rank is "leader", "assist" or "member", kind "party", "raid" or nil (alone).
local function group(kind, rank)
    stub.SetGroup(kind ~= nil, kind == "raid", kind == "raid" and 10 or kind and 3 or 0)
    stub.units.player.leader, stub.units.player.assist = rank == "leader", rank == "assist"
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    settle()
end

local function load(o)
    local DUI, ns, UF = W.Load({ on = o.raid == true, party = o.party == true })
    group(o.kind, o.rank or "leader")
    return DUI, ns, UF
end

local function drawn(UF)
    local tab = UF.Leader.tab
    return tab ~= nil and tab:IsShown() and not tab.leaving
end

-- Whether the tab shows, by group, rank and Daylight UI's two settings.
local function answers(party, raid)
    local DUI, ns, UF = load({ party = party, raid = raid })
    if party then T.truthy(ns.Party.StoodIn(), ns.Party.Why()) end
    if raid then T.truthy(ns.Raid.StoodIn(), ns.Raid.Why()) end
    local out = {}
    for _, inParty in ipairs({ false, true }) do
        DUI:Set("UnitFrames", "raid.showInParty", inParty)
        for _, show in ipairs({ "lead", "tank", "party" }) do
            DUI:Set("UnitFrames", "leader.show", show)
            for _, kind in ipairs({ "party", "raid", "alone" }) do
                for _, rank in ipairs({ "leader", "assist", "member" }) do
                    group(kind ~= "alone" and kind or nil, rank)
                    out[#out + 1] = table.concat({ tostring(inParty), show, kind, rank, tostring(drawn(UF)) }, " ")
                end
            end
        end
    end
    W.Clean()
    return out
end

T.test("leader tools: with PenUltimate UI's Party, Raid or both on, the tab shows whenever Daylight UI's frames would show it", function()
    local own = answers(false, false)
    local seen = table.concat(own, "\n")
    T.truthy(seen:find("false lead party leader true", 1, true) and seen:find("false lead raid assist true", 1, true))
    T.truthy(seen:find("false lead party member false", 1, true) and seen:find("false party party member true", 1, true))
    for _, on in ipairs({ { true, false }, { false, true }, { true, true } }) do
        local ours = answers(on[1], on[2])
        for i, want in ipairs(own) do T.eq(ours[i], want, "party " .. tostring(on[1]) .. ", raid " .. tostring(on[2])) end
    end
end)

T.test("leader tools: the buttons ask the game, and the markers are Daylight UI's secure ones", function()
    local _, _, UF = load({ party = true, kind = "party" })
    local L = UF.Leader
    T.truthy(drawn(UF) and L.tab:IsVisible(), "a tab to click")
    stub.secure = true
    L.tab:Click()
    T.truthy(L.card:IsShown())
    stub.groupCalls = {}
    L.readyButtons[1].button:Click()
    L.readyButtons[2].button:Click()
    L.pullButtons[2].button:Click()
    T.eq(table.concat(stub.groupCalls, " "), "DoReadyCheck() InitiateRolePoll() DoCountdown(10)")
    T.eq(_G.DaylightUILeaderTarget1:GetAttribute("macrotext"), "/tm 8")
    T.eq(_G.DaylightUILeaderWorld1:GetAttribute("type"), "worldmarker")
    T.truthy(_G.DaylightUILeaderTarget1:IsProtected())
    W.Clean()
end)

T.test("leader tools: Party and PenUltimate UI switched on and off leave the tab and the open card alone", function()
    local DUI, ns, UF = load({ kind = "party" })
    DUI:Set("general", "motion", false)
    local L = UF.Leader
    L.tab:Click()
    T.truthy(L.card:IsShown(), "open on Daylight UI's party")
    local hidden = 0
    for _, f in ipairs({ L.tab, L.card }) do f:HookScript("OnHide", function() hidden = hidden + 1 end) end
    for _, step in ipairs({ { "party.enabled", true }, { "party.enabled", false }, { "party.enabled", true },
        { "enabled", false }, { "enabled", true } }) do
        ns.Daylight.SetOwn(step[1], step[2])
        settle()
        T.eq(ns.Party.StoodIn(), step[2])
        T.truthy(drawn(UF) and L.IsOpen() and L.card:IsShown(), step[1] .. " " .. tostring(step[2]))
    end
    T.eq(hidden, 0, "neither was hidden for a moment")
    W.Clean()
end)

T.test("leader tools: raid frames the player has off keep the tools away in a raid, as with Daylight UI alone", function()
    local DUI, ns, UF = load({ party = true })
    DUI:Set("UnitFrames", "raid.enabled", false)
    ns.Daylight.SetOwn("raid.enabled", true)
    group("raid", "leader")
    T.falsy(ns.Raid.StoodIn(), "refused: Daylight UI's raid was off")
    T.falsy(drawn(UF))
    group("party", "leader")
    T.truthy(drawn(UF), "the party's are there")
    W.Clean()
end)

T.test("leader tools: the player taking Daylight UI's party back, then off, decides again", function()
    local DUI, ns, UF = load({ party = true, kind = "party" })
    DUI:Set("UnitFrames", "party.enabled", true)
    settle()
    T.falsy(ns.Party.StoodIn(), "PenUltimate UI's yields")
    T.truthy(drawn(UF))
    DUI:Set("UnitFrames", "party.enabled", false)
    settle()
    T.falsy(drawn(UF), "no party frames at all: no tools")
    W.Clean()
end)

T.test("leader tools: joining, a promotion and leaving in a fight wait for its end", function()
    local _, _, UF = load({ party = true, raid = true, rank = "member" })
    stub.secure = true
    T.falsy(drawn(UF), "alone")
    group("party", "member")
    T.falsy(drawn(UF))
    stub.EnterCombat()
    group("party", "leader")
    T.falsy(drawn(UF), "promoted in a fight")
    stub.LeaveCombat()
    settle()
    T.truthy(drawn(UF), "the fight is over")
    stub.EnterCombat()
    UF.Leader.tab:Click()
    T.truthy(UF.Leader.card:IsShown(), "the tab opens the card in a fight")
    T.truthy(_G.DaylightUILeaderTarget1:IsVisible())
    group("raid", "assist")
    T.truthy(drawn(UF) and UF.Leader.card:IsShown(), "the group turned into a raid")
    UF.Leader.tab:Click()
    T.falsy(UF.Leader.card:IsShown())
    group(nil)
    T.truthy(drawn(UF), "gone from the group, protected until the fight ends")
    stub.LeaveCombat()
    settle()
    T.falsy(drawn(UF))
    W.Clean()
end)

T.test("leader tools: Party switched on in a fight takes over after it, and the tab never leaves", function()
    local _, ns, UF = load({ kind = "party" })
    stub.secure = true
    stub.EnterCombat()
    ns.Daylight.SetOwn("party.enabled", true)
    settle()
    T.falsy(ns.Party.StoodIn())
    T.truthy(drawn(UF))
    stub.LeaveCombat()
    settle()
    T.truthy(ns.Party.StoodIn(), ns.Party.Why())
    T.truthy(drawn(UF))
    W.Clean()
end)

T.test("leader tools: the unlock handle, /dui leader and Daylight UI's switch for them work as ever", function()
    local DUI, _, UF = load({ party = true, kind = "party", rank = "member" })
    local L = UF.Leader
    T.falsy(drawn(UF), "a member who isn't shown it")
    DUI.RunCommand("leader")
    settle()
    T.truthy(drawn(UF) and L.IsOpen(), "asked for by hand")
    DUI.RunCommand("leader")
    settle()
    group("party", "leader")
    T.truthy(DUI.Movers.Get(L.MOVER).active(), "the handle shows in unlock mode")
    DUI:Set("UnitFrames", "leader.enabled", false)
    settle()
    T.falsy(drawn(UF))
    T.falsy(DUI.Movers.Get(L.MOVER).active())
    W.Clean()
end)

T.test("leader tools: Daylight UI's settings are not written, and a switch of PenUltimate UI's profile keeps the tools", function()
    local DUI, ns, UF = load({ party = true, raid = true, kind = "party" })
    for _, piece in ipairs({ "party", "raid" }) do
        T.eq(DUI:Get("UnitFrames", piece .. ".enabled"), false, "Daylight UI's own " .. piece .. " stays off")
        T.isnil(getmetatable(UF.Leader.db[piece]), "its settings are the plain table")
    end
    ns.Profiles.Create("Look", "full")
    T.eq(ns.Profiles.Use(P.id(ns, "Look")), true)
    settle()
    T.falsy(ns.Party.StoodIn(), "PenUltimate UI is down until the reload")
    T.truthy(drawn(UF), "Daylight UI's frames are back, and the tools with them")
    DUI, ns, UF = W.Load({ on = false, saved = P.logout(DUI) })
    ns.Daylight.SetOwn("party.enabled", true)
    group("party", "leader")
    T.truthy(ns.Party.StoodIn(), ns.Party.Why())
    T.truthy(drawn(UF), "after the reload")
    W.Clean()
end)

T.test("leader tools: PenUltimate UI's stand-ins do not gray Daylight UI's page for them", function()
    local DUI, ns = load({ party = true, raid = true, kind = "party" })
    local page = DUI.Options.GetPage("UnitFrames.leader")
    local function grayed(key)
        for _, item in ipairs(page.groups[1].items) do
            if item.key == key then return DUI.Options.IsDisabled(page, item) end
        end
    end
    T.eq(grayed("leader.enabled"), false)
    T.eq(grayed("leader.show"), false)
    DUI:Set("UnitFrames", "leader.enabled", false)
    T.eq(grayed("leader.show"), true, "their own switch still grays the rest")
    for _, piece in ipairs({ "party", "raid" }) do
        ns.Daylight.SetOwn(piece .. ".enabled", false)
        DUI:Set("UnitFrames", piece .. ".enabled", false)
    end
    T.eq(grayed("leader.enabled"), true, "no frames at all")
end)

T.test("leader tools: without Daylight UI's functions PenUltimate UI's Party still stands in", function()
    local _, ns = W.Load({ on = false })
    local get = ns.DUI.GetModule
    local u = get(ns.DUI, "UnitFrames").ns
    local holder, page = u.Leader.Holder, ns.DUI.Options.GetPage
    u.Leader.Holder, ns.DUI.Options.GetPage = nil, nil
    T.truthy(ns.Daylight.Run(ns.Daylight.LeaderTools))
    u.Leader.Holder, ns.DUI.Options.GetPage = holder, page
    W.Clean()
end)
