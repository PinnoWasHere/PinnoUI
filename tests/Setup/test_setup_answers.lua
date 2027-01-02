local stub = require("stub")
local W = require("import_world")
local F = require("first_login")

-- What the first-time setup's answers change, and that a preview leaves nothing behind (Setup/Answers.lua).

-- A profile the player set up in Daylight UI before PenUltimate UI came.
local function daylightOnly()
    return W.without(function(D)
        D.Installer.Install("DPS/Tank")
        D:Set("ActionBars", "look.border", 4)
        D.Installer.MarkSeen()
    end, {})
end

local function newcomer()
    local DUI, ns = F.login(daylightOnly())
    ns.Answers.Begin()
    return DUI, ns, ns.Answers
end

-- PenUltimate UI's settings as plain values, without what no player set.
local function flat(ns)
    local out = {}
    local function walk(t, at)
        for k, v in next, t do
            local path = at .. tostring(k)
            if type(v) == "table" then walk(v, path .. ".") else out[path] = v end
        end
    end
    walk(ns.mod.db, "")
    return out
end

local function differ(a, b)
    local out = {}
    for k, v in pairs(a) do if b[k] ~= v then out[#out + 1] = k end end
    for k in pairs(b) do if a[k] == nil then out[#out + 1] = k end end
    table.sort(out)
    return table.concat(out, " ")
end

T.test("setup: a player new to PenUltimate UI is asked, and until then PenUltimate UI draws nothing", function()
    local _, ns, A = newcomer()
    T.eq(A.State(), "ask")
    T.falsy(ns.IsOn("enabled"))
    T.falsy(ns.Player.StoodIn(), "Daylight UI's own frame is still there")
    T.eq(select(1, A.Count()), 8, "and every module is picked")
    T.eq(A.Style("face"), "eyes")
    T.eq(A.Style("map"), "apart")
    T.eq(A.Style("quests"), "roomy")
    T.eq(A.Style("threat"), "left")
    T.eq(A.Style("text"), "ink")
    T.eq(A.Style("buttons"), "lean")
    T.eq(A.Style("group"), "round")
    T.eq(A.Changes(), 0)
end)

T.test("setup: a buff painted before PenUltimate UI's module is up leaves a new player's setup to ask", function()
    local file = daylightOnly()
    local fire, drawn = stub.FireEvent, nil
    stub.FireEvent = function(event, ...)
        if event == "PLAYER_LOGIN" then
            local module = DaylightUI:GetModule("PenUltimateUI")
            local start = module.OnEnable
            module.OnEnable = function(...)
                PenUltimateUI.Early(function() drawn = PenUltimateUI.IsOn("enabled") end)
                return start(...)
            end
        end
        return fire(event, ...)
    end
    local ok, _, ns = pcall(F.login, file)
    stub.FireEvent = fire
    T.truthy(ok, tostring(_))
    T.eq(drawn, false, "the early paint finds PenUltimate UI off")
    T.eq(ns.Answers.State(), "ask")
    T.truthy(ns.Setup.IsOpen())
end)

T.test("setup: seeing the picks on the screen and going back leaves every setting as it was", function()
    local _, ns, A = newcomer()
    A.Show(true)
    A.Show(false)
    local before = flat(ns)
    for _, topic in ipairs(A.STYLE) do
        for _, option in ipairs(topic.options) do
            A.SetStyle(topic.id, option.id)
            A.SetModule("bars", option ~= topic.options[1])
            A.Show(true)
            T.truthy(ns.IsOn("enabled"), "on the screen")
            for _, s in ipairs(option.sets) do
                local id, key = s[1]:match("^(%a+)/(.+)$")
                local have = not id and ns.Get(s[1]) or nil
                if id == "threat" then have = ns.Threat.Settings()[key]
                elseif id then have = (id == "player" and ns.Player or ns.Player.Target).Store()[key]
                elseif have == nil then have = false end
                T.eq(have, s[2], topic.id .. " " .. option.id .. " " .. s[1])
            end
            A.Show(false)
            T.eq(differ(before, flat(ns)), "", topic.id .. " " .. option.id .. " put back")
        end
        A.SetStyle(topic.id, topic.options[1].id)
    end
end)

T.test("setup: a logout while the picks are on the screen saves none of them", function()
    local _, ns, A = newcomer()
    A.SetStyle("map", "drawer")
    A.Show(true)
    T.truthy(ns.IsOn("minimap.joined"))
    local _, after = F.login(W.logout())
    T.eq(after.Answers.State(), "ask", "and the setup asks again")
    T.falsy(after.IsOn("enabled"))
    T.falsy(after.IsOn("minimap.joined"))
end)

T.test("setup: Finish keeps the picks over a reload, and is not asked again", function()
    local _, ns, A = newcomer()
    A.SetModule("bars", false)
    A.SetStyle("face", "fight")
    A.SetStyle("map", "drawer")
    A.SetStyle("quests", "compact")
    T.eq(A.Finish(), false, "no reload")
    local _, after = F.login(W.logout())
    T.eq(after.Answers.State(), "done")
    T.truthy(after.IsOn("enabled"))
    T.falsy(after.IsOn("actionbars.enabled"))
    T.truthy(after.IsOn("windows.enabled"))
    after.Answers.Begin()
    T.eq(after.Answers.Style("face"), "fight")
    T.eq(after.Answers.Style("map"), "drawer")
    T.eq(after.Answers.Style("quests"), "compact")
    T.falsy(after.Answers.Has("bars"))
    T.eq(after.Player.Target.Store()["eyes.art"], "breakout", "the target follows")
end)

T.test("setup: Undo it all and Not now leave Daylight UI as it was", function()
    local _, ns, A = newcomer()
    A.Finish()
    T.truthy(ns.Player.StoodIn())
    T.eq(A.Undo(), false)
    T.falsy(ns.IsOn("enabled"))
    T.falsy(ns.Player.StoodIn())

    _, ns, A = newcomer()
    A.Leave()
    local _, after = F.login(W.logout())
    T.eq(after.Answers.State(), "done")
    T.falsy(after.IsOn("enabled"), "it stays off")
end)

T.test("setup: PenUltimate UI's layout comes as a new profile with the picks in it; the player's own stays, and Undo goes back to it", function()
    local DUI, ns, A = newcomer()
    T.truthy(A.CanMove())
    A.SetColor("night")
    A.SetModule("buffs", false)
    A.SetStyle("face", "always")
    A.SetPlaces("ours")
    T.eq(A.Finish(), true, "a reload")
    T.eq(DUI.DB.ActiveName(), "DPS/Tank", "nothing changes before it")
    local file = W.logout()
    T.eq(file.profileData["DPS/Tank"].modules.ActionBars.look.border, 4, "the player's own profile is as it was")
    DUI, ns = F.login(file)
    T.eq(DUI.DB.ActiveName(), F.NAME)
    local win = ns.Setup.Window()
    T.truthy(ns.Setup.IsOpen(), "the setup is back by itself")
    T.eq(win.page, "done")
    T.eq(win.pages.done.lines[1][2]:GetText(), "Night ink")
    T.eq(ns.Palette.Chosen(), "night")
    T.eq(win.pages.done.lines[2][2]:GetText(), "7 of 8")
    T.eq(win.pages.done.lines[4][2]:GetText(), "PenUltimate UI's layout")
    T.eq(ns.Answers.State(), "done", "and does not come again")
    T.falsy(ns.IsOn("buffs.enabled"))
    T.truthy(ns.IsOn("player.enabled"))
    T.eq(ns.Player.Store()["eyes.art"], "splash")
    T.falsy(ns.Answers.CanMove(), "it is on it now")
    ns.Answers.Begin()
    ns.Answers.SetModule("chat", false)
    ns.Answers.Finish()
    T.eq(ns.Answers.Undo(), false, "a later run's Undo takes back that run alone")
    T.truthy(ns.IsOn("chat.enabled"))
    T.eq(ns.Answers.Undo(), true)
    DUI = F.login(W.logout())
    T.eq(DUI.DB.ActiveName(), "DPS/Tank")
end)

T.test("setup: a color preset is seen without being saved, kept by Finish, and Undo brings the player's own colors back", function()
    local _, ns, A = newcomer()
    T.eq(A.Color(), "full")
    stub.units.player = { name = "Pinno", class = "WARLOCK", isPlayer = true }
    ns.Palette.Draw()
    T.truthy(ns.Style.TitleBar, "Full color's title bars")
    ns.Links.SetGlobal("color.gold", { 0, 0, 1 })
    A.Begin()
    A.SetColor("dark")
    A.Show(true)
    T.falsy(ns.Style.TitleBar, "Dark Mode on the screen")
    T.eq(ns.Palette.Chosen(), "full", "and not saved")
    A.Show(false)
    T.truthy(ns.Style.TitleBar)
    T.eq(ns.Links.Global("color.gold")[3], 1, "the player's own gold")
    A.Finish()
    T.eq(ns.Palette.Chosen(), "dark")
    T.falsy(ns.Style.TitleBar)
    T.eq(ns.Links.Stored("color.gold"), nil, "a preset sets every color")
    A.Undo()
    T.eq(ns.Palette.Chosen(), "full")
    T.eq(ns.Links.Stored("color.gold")[3], 1)
    T.truthy(ns.Style.TitleBar)
end)

T.test("setup: colors left as they are keep what the player changed", function()
    local _, ns, A = newcomer()
    ns.Links.SetGlobal("color.gold", { 0, 0, 1 })
    A.Begin()
    A.SetModule("bars", false)
    A.Finish()
    T.eq(ns.Links.Stored("color.gold")[3], 1)
end)

T.test("setup: what another addon draws starts unpicked for a new player", function()
    local _, ns, A = newcomer()
    stub.loadedAddOns.Bartender4, stub.loadedAddOns.Grid2 = true, true
    A.Begin()
    T.falsy(A.Has("bars"))
    T.falsy(A.Has("group"), "Grid2 draws the party and the raid")
    T.truthy(A.Has("frames"))
    T.eq(A.Rests(A.Topic("buttons")), "Bartender4 draws these")
    T.eq(A.Summary()[2][2], "6 of 8, Bartender4 keeps the bars")
    A.Finish()
    A.Begin()
    A.SetModule("bars", true)
    A.Finish()
    A.Begin()
    T.truthy(A.Has("bars"), "a player who picked it keeps it")
    T.truthy(ns.IsOn("actionbars.enabled"))
    stub.loadedAddOns.Bartender4, stub.loadedAddOns.Grid2 = nil, nil
end)

T.test("setup: a player from before it is never asked, and /puui setup opens with their own answers", function()
    local file = daylightOnly()
    file.profileData["DPS/Tank"].modules.PenUltimateUI = { start = 1, comic = 1, actionbars = { style = "cut" }, buffs = { enabled = false } }
    local _, ns = F.login(file)
    T.eq(ns.Answers.State(), nil)
    T.truthy(ns.IsOn("enabled"))
    ns.Answers.Begin()
    T.eq(ns.Answers.Style("buttons"), "cut")
    T.truthy(ns.Answers.Changed("buttons"))
    T.truthy(ns.Answers.Has("buffs"), "the totems are still on")
    ns.Answers.Finish()
    T.falsy(ns.IsOn("buffs.enabled"), "a module left picked keeps what is off in it")
end)

T.test("setup: every module's switches go off with it, the boss frames too", function()
    local _, ns, A = newcomer()
    ns.Daylight.SetOwn("boss.enabled", true)
    A.Begin()
    for _, e in ipairs(A.MODULES) do A.SetModule(e.id, false) end
    A.Finish()
    local left = {}
    for key, d in pairs(ns.DEFAULTS) do
        if type(d) == "table" and d.enabled ~= nil and ns.IsOn(key .. ".enabled") then left[#left + 1] = key end
    end
    table.sort(left)
    T.eq(table.concat(left, " "), "portraits", "the portraits go with their frames")
end)
