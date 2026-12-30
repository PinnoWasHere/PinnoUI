local stub = require("stub")
local R = require("reach")
local W = require("tooltip_world")
require("former_look").Use()

-- What Codex found in PinnoUI's button on every button (docs/tasks/global-controls.yaml, fix1), on Daylight UI's real builders in a fake
-- game. That a button follows the box it sits in is test_shells_walk's.

-- Frames until the look for older buttons is over, with the most frames of the game asked in one. first: runs before them, counted too.
local function search(ns, first)
    local real, most, all, ticks, n = EnumerateFrames, 0, 0, 0, 0
    _G.EnumerateFrames = function(f) n = n + 1 return real(f) end
    if first then first() end
    most, all = n, n
    for _ = 1, 400 do
        n = 0
        stub.RunTimersOnce()
        most, all, ticks = math.max(most, n), all + n, ticks + 1
        if not ns.WindowButtons.Searched or ns.WindowButtons.Searched() then break end
    end
    _G.EnumerateFrames = real
    stub.RunTimers()
    return most, all, ticks
end

local function load(on)
    local DUI, ns = stub.LoadPlugin({ module = true, skins = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
    end })
    stub.RunTimers()
    if on ~= false then
        R.set(ns, "enabled", true)
        search(ns)
    end
    return DUI, ns, DUI.Skins.Kit()
end

local function place(b)
    b:SetSize(120, 24)
    b:SetPoint("CENTER", b:GetParent(), "CENTER", 0, 0)
    return b
end

local function button(DUI, parent) return place(DUI.Widgets.Button(parent or UIParent, "Accept")) end

local function game(parent, kind)
    local b = place(CreateFrame(kind or "Button", nil, parent or UIParent))
    if kind ~= "DropdownButton" then b:SetText("Accept") end
    return b
end

local function edge(ns, b, side) return R.vc(ns.WindowButtons.Housing(b).edges[side or "left"])[4] end

T.test("buttons fix1: the quest page's follow Quest details, turned off before a quest is open", function()
    local Q = require("quests_world")
    local DUI, ns, qns = Q.load()
    if DUI.IS_RETAIL then return end                -- the journal is the game's own there
    Q.set(ns, "detailsOn", false)
    Q.set(ns, "enabled", true)
    search(ns)
    local f = Q.open(qns)
    qns.Journal.ShowQuest(1)
    Q.settle()
    local foot = qns.Journal.frame.quest.footer.buttons
    T.truthy(#foot > 0, "fixture: the page's buttons")
    for i, b in ipairs(foot) do
        T.falsy(ns.WindowButtons.On(b), "button " .. i .. " is Daylight UI's")
        T.truthy(b.outline:IsShown() and b.fill:IsShown(), "and drawn by it")
    end
    T.truthy(f ~= nil and ns.WindowButtons.Why(foot[1]).id == "window", "its window's switch is the reason")
    R.noErrors()
end)

T.test("buttons fix1: a dropdown's icon is a button, a check box is none, made before or after", function()
    local _, ns, Kit = load(false)
    local function icon(kind)
        local b = game(nil, kind)
        b.Icon = b:CreateTexture()
        b.Icon:SetAllPoints(b)
        Kit.IconButton(b)
        return Kit.ShellOf(b).host
    end
    local early, box = icon("DropdownButton"), CreateFrame("CheckButton", nil, UIParent)
    Kit.Shell(box, "control")
    R.set(ns, "enabled", true)
    search(ns)
    T.truthy(ns.WindowButtons.On(early), "found")
    T.truthy(ns.WindowButtons.On(icon("DropdownButton")), "made after")
    T.falsy(ns.WindowButtons.On(box), "a check box")
    R.noErrors()
end)

T.test("buttons fix1: the primary action's edge follows Daylight UI's tone with no repaint", function()
    local DUI, ns = load()
    local b = button(DUI)
    b.SetOff(false)
    DUI.Win.Parts.Tone(b, "main")
    T.near(edge(ns, b, "top"), 1, 1e-6, "Post")
    DUI.Win.Parts.Tone(b, "no")
    T.near(edge(ns, b, "top"), 0.45, 1e-6, "Post anyway")
    T.truthy(DUI.API.MainButton(b), "a plugin's")
    T.near(edge(ns, b, "top"), 1, 1e-6, "main again")
    R.noErrors()
end)

T.test("buttons fix1: one turned off with the game's own call is dim", function()
    local DUI, ns = load()
    local b = button(DUI)
    for name, off in pairs({ Disable = function() b:Disable() end, SetEnabled = function() b:SetEnabled(false) end }) do
        off()
        T.near(edge(ns, b), 0.45 * 0.42, 1e-6, name)
        b:Enable()
        T.near(edge(ns, b), 0.45, 1e-6, "Enable")
    end
    b.SetOff(true)
    b.SetOff(false)
    T.near(edge(ns, b), 0.45, 1e-6, "Daylight UI's own call")

    -- The trainer's Train all with nothing to learn.
    local quiet = button(DUI)
    ns.Daylight.SetOwn("windows.otherOn", false)
    quiet:Disable()
    ns.Daylight.SetOwn("windows.otherOn", true)
    T.near(edge(ns, quiet), 0.45 * 0.42, 1e-6, "turned off while the look was off")
    R.noErrors()
end)

T.test("buttons fix1: off gives back what Daylight UI last drew, the lit line too", function()
    local DUI, ns = load(false)
    local pieces = { "outline", "band", "fill", "lit" }
    local plain = button(DUI, CreateFrame("Frame", "PinnoUIPlain", UIParent))     -- left out: Daylight UI's all along
    local b = button(DUI)
    R.set(ns, "enabled", true)
    search(ns)
    T.truthy(ns.WindowButtons.On(b) and not ns.WindowButtons.On(plain), "fixture")
    local function both(f) f(plain) f(b) end
    local function same(what)
        ns.Daylight.SetOwn("windows.otherOn", false)
        for _, k in ipairs(pieces) do
            T.eq(b[k]:IsShown(), plain[k]:IsShown(), what .. ": " .. k)
            T.eq(table.concat(R.vc(b[k]), " "), table.concat(R.vc(plain[k]), " "), what .. ": the color of " .. k)
        end
        ns.Daylight.SetOwn("windows.otherOn", true)
        T.truthy(ns.WindowButtons.On(b), what .. ": on again")
    end
    same("at rest")
    both(function(x) x:GetScript("OnMouseDown")(x) end)
    both(function(x) x:Hide() end)
    both(function(x) x:Show() end)
    T.falsy(plain.lit:IsShown(), "fixture: Daylight UI leaves its line hidden")
    same("gone while held")
    both(function(x) x:GetScript("OnMouseUp")(x) end)
    same("let go")
    both(function(x) x:GetScript("OnMouseDown")(x) end)
    same("held")
    both(function(x) x:GetScript("OnMouseUp")(x) end)
    both(function(x) DUI.Win.Parts.Tone(x, "main") x.Paint() end)
    same("made the primary action")
    R.noErrors()
end)

T.test("buttons fix1: a window's new scale lays its buttons' edges again, once", function()
    local DUI, ns, Kit = load()
    local f = CreateFrame("Frame", "ScaledWindow", UIParent)
    f:SetSize(400, 300)
    f:SetPoint("CENTER")
    local WS = stub.skins.WindowScale
    _G.UIPanelWindows = { ScaledWindow = { area = "left" } }
    WS.Start({})
    local list = { game(f), button(DUI, f), button(DUI, f) }
    Kit.Button(list[1])
    stub.RunTimers()
    local drawn, real = 0, ns.Windows.Kit.DrawButton
    ns.Windows.Kit.DrawButton = function(...) drawn = drawn + 1 return real(...) end
    local function follows(what, n)
        stub.RunTimers()
        T.eq(drawn, n or #list, what .. ": each drawn once")
        for _, b in ipairs(list) do
            T.near(ns.WindowButtons.Housing(b).edges.at, DUI.Pixel.Px(b, 1), 1e-9, what .. ": one pixel")
        end
        drawn = 0
    end
    WS.Wheel("ScaledWindow", 1)
    WS.Wheel("ScaledWindow", 1)
    WS.Wheel("ScaledWindow", 1)
    follows("three notches of the wheel over a game's window")
    f:SetScale(0.8)
    DUI.Fire("SettingChanged", "AuctionHouse", "scale", 0.8)
    follows("a window of Daylight UI's")
    WS.Apply("ScaledWindow")
    follows("its saved scale put back")
    WS.Apply("ScaledWindow")
    stub.RunTimers()
    T.eq(drawn, 0, "no new scale: none drawn")
    local perfect = DUI.Pixel.perfect
    DUI.Pixel.perfect = perfect * 2
    ns.DUI.Fire("StyleChanged")
    follows("a new UI scale", ns.WindowButtons.Dressed())
    DUI.Pixel.perfect = perfect
    ns.Windows.Kit.DrawButton = real
    _G.UIPanelWindows = nil
    R.noErrors()
end)

T.test("buttons fix2: one dressed for the first time under the pointer is drawn lit", function()
    local DUI, ns, Kit = load()
    local host = CreateFrame("Frame", "DaylightUISocial", UIParent)
    ns.Daylight.SetOwn("windows.socialOn", false)
    local own, theirs = button(DUI, host), game(host)
    Kit.Button(theirs)
    stub.RunTimers()
    stub.EnterCombat()
    ns.Daylight.SetOwn("windows.socialOn", true)
    for _, b in ipairs({ own, theirs }) do b:GetScript("OnEnter")(b) end

    -- A picked button's trace stays lit with the pointer elsewhere, here on a window over it.

    local picked = button(DUI, host)
    picked.IsMouseOver = function() return true end
    picked.SetActive(true)
    picked.Light(false)
    stub.LeaveCombat()
    stub.RunTimers()
    local rest = button(DUI, host)
    stub.RunTimers()
    for name, b in pairs({ ["Daylight UI's"] = own, ["the game's"] = theirs }) do
        T.truthy(ns.WindowButtons.On(b), name .. ": dressed")
        T.truthy(edge(ns, b) > edge(ns, rest), name .. ": lit")
        b:GetScript("OnLeave")(b)
        T.near(edge(ns, b), edge(ns, rest), 1e-6, name .. ": at rest once left")
    end
    T.near(edge(ns, picked), edge(ns, rest), 1e-6, "a picked one the pointer is not on")
    R.noErrors()
end)

T.test("buttons fix2: a scale slider still held lays the edges at the scale Daylight UI takes a moment later", function()
    local DUI, ns = load()
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(400, 300)
    f:SetPoint("CENTER")
    local b = button(DUI, f)
    stub.RunTimers()

    -- Daylight UI's own order for a held step: the module's turn is timed, then the setting is told (Core.lua 1054-1134).

    local real, now, timed = C_Timer.After, 0, {}
    C_Timer.After = function(t, run) timed[#timed + 1] = { now + t, run } end
    C_Timer.After(DUI.HELD_EVERY, function() DUI.AfterCombat(function() f:SetScale(0.7) end, "test") end)
    DUI.Fire("SettingChanged", "Character", "scale", 0.7)
    stub.EnterCombat()
    for i = 1, 60 do
        now = now + 1 / 60
        if i == 30 then stub.LeaveCombat() end
        local all = timed
        timed = {}
        for _, t in ipairs(all) do if t[1] <= now then t[2]() else timed[#timed + 1] = t end end
    end
    C_Timer.After = real
    T.near(ns.WindowButtons.Housing(b).edges.at, DUI.Pixel.Px(b, 1), 1e-9, "one pixel at the new scale")
    R.noErrors()
end)

T.test("buttons fix1: older buttons are looked for a few frames at a time, once a session", function()
    local DUI, ns, Kit = load(false)
    local list = {}
    for i = 1, 30 do list[i] = button(DUI) end
    local hidden = button(DUI)
    hidden:Hide()
    R.set(ns, "otherOn", false)
    R.set(ns, "enabled", true)
    local most, all = search(ns, function()
        ns.Daylight.SetOwn("windows.otherOn", true)
        stub.RunTimersOnce()

        -- Off and on in the middle goes on where it was.
        ns.Daylight.SetOwn("windows.otherOn", false)
        local between = button(DUI)
        ns.Daylight.SetOwn("windows.otherOn", true)
        T.truthy(ns.WindowButtons.On(between), "one made while it was off")
    end)
    local frames, f = 0, EnumerateFrames()
    while f do frames, f = frames + 1, EnumerateFrames(f) end
    T.truthy(most > 0 and most <= 1000, "at most 1000 in one frame: " .. most)
    T.truthy(all <= frames + 1, "each asked once: " .. all .. " of " .. frames)
    stub.RunTimers()
    for i, b in ipairs(list) do T.truthy(ns.WindowButtons.On(b), "button " .. i) end
    T.truthy(ns.WindowButtons.On(hidden), "a hidden one")

    -- The Skins' module started late, a setting, off and on: never again.
    local page = game()
    ns.Daylight.SetOwn("windows.otherOn", false)
    Kit.PageButton(page, "left")
    local _, more = search(ns, function()
        ns.Daylight.SetOwn("windows.otherOn", true)
        T.truthy(ns.WindowButtons.On(page), "a Skins button made while it was off")
        ns.Daylight.SetOwn("windows.buttonEdgeAlpha", 0.6)
    end)
    T.eq(more, 0, "no frame asked again")
    R.noErrors()
end)

T.test("buttons fix1: what the look for older buttons costs over 80,000 frames, the Skins on", function()
    local DUI, ns, Kit = load(false)
    for _ = 1, 200 do button(DUI) end
    for _ = 1, 200 do Kit.PageButton(game(), "left") end
    R.set(ns, "otherOn", false)
    R.set(ns, "enabled", true)
    ns.Shells.Apply = function() end
    local n, f = 0, EnumerateFrames()
    while f do n, f = n + 1, EnumerateFrames(f) end
    local plain = CreateFrame("Frame")
    for _ = n + 2, 80000 do CreateFrame("Frame") end
    ns.Daylight.SetOwn("windows.otherOn", true)
    local most, all, ticks = 0, 0, 0
    while not ns.WindowButtons.Searched() do
        local c = W.cost(stub.RunTimersOnce)
        most, all, ticks = math.max(most, c), all + c, ticks + 1
    end
    local bare = W.cost(function() ns.Daylight.Buttons.Search(plain, ns.WindowButtons.SEARCH, error) end)
    print(("    80,000 frames, 400 buttons: %d frames of the game, the most in one %d Lua instructions, one with no button %d, all %d"):format(ticks, most, bare, all))
    for _ = 1, 5 do stub.RunTimers() end
    T.truthy(ns.WindowButtons.Dressed() >= 400, "all dressed")
    T.truthy(ticks <= 90, "over in " .. ticks)
    T.truthy(bare <= 137900, "a frame with no button, field, chip, tab or scrollbar: " .. bare)     -- measured 131270
    T.truthy(most <= 415000, "a frame with the most buttons: " .. most)
    R.noErrors()
end)

T.test("buttons fix1: a protected button is dressed first in a fight, and nothing of it but its textures is touched", function()
    local DUI, ns, Kit = load()
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(300, 200)
    host:SetPoint("CENTER")
    local b, own, page = game(host), nil, game(host)
    b.__protected, page.__protected = true, true
    stub.secure = true
    stub.EnterCombat()
    local ok, err = pcall(function()
        T.truthy(b:IsProtected() and not pcall(b.Hide, b), "fixture: a change to it is blocked")
        Kit.Button(b)
        Kit.PageButton(page, "left")
        own = place(CreateFrame("Button", nil, UIParent))
        own.__protected = true
        DUI.Widgets.ButtonLook(own)
        for what, x in pairs({ button = b, page = page, own = own }) do
            T.truthy(ns.WindowButtons.On(x) and ns.WindowButtons.Housing(x).well:IsShown(), what .. " dressed in the fight")
            for _, m in ipairs({ "Enable", "Disable", "SetEnabled" }) do T.eq(rawget(x, m), nil, what .. ": its " .. m .. " is the game's") end
        end
        ns.Daylight.SetOwn("windows.otherOn", false)
        T.falsy(ns.WindowButtons.On(b) or ns.WindowButtons.On(page) or ns.WindowButtons.On(own), "and given back in it")
    end)
    stub.LeaveCombat()
    stub.secure = false
    T.truthy(ok, err)
    R.noErrors()
end)

T.test("buttons fix1: a confirm box opened by a controller runs no code of an addon's inside it, dressed", function()
    local _, ns, Kit = load()
    local pop = CreateFrame("Frame", "AConfirmBox", UIParent)
    pop:SetSize(320, 120)
    pop:SetPoint("CENTER")
    pop:Hide()
    local yes, no = game(pop), game(pop)
    Kit.Button(yes, pop)
    Kit.PageButton(no, "left", pop)
    pop:Show()
    stub.RunTimers()
    T.truthy(ns.WindowButtons.On(yes) and ns.WindowButtons.On(no), "dressed")
    T.eq(table.concat(stub.AddonScriptsInside(pop), ", "), "", "addon code inside the box")
    for _, b in ipairs({ yes, no }) do
        for _, m in ipairs({ "Show", "Hide", "SetShown", "Enable", "Disable", "SetEnabled", "SetSize", "SetScale" }) do
            T.eq(rawget(b, m), nil, m .. " is the game's own")
        end
    end

    -- Daylight UI reads the state of each while the box is up.
    local function poll() Kit.quietPoller:GetScript("OnUpdate")(Kit.quietPoller, 0.016) end
    yes:Disable()
    no:Disable()
    poll()
    T.near(edge(ns, yes), 0.45 * 0.42, 1e-6, "off is dim")
    T.near(edge(ns, no), 0.45 * 0.42, 1e-6, "a page button's too")
    yes:Enable()
    no:Enable()
    poll()
    yes:SetButtonState("PUSHED")
    poll()
    pop:Hide()
    ns.Daylight.SetOwn("windows.otherOn", false)
    T.falsy(Kit.ButtonOf(yes).lit:IsShown(), "expired while pressed, then off: the line stays as Daylight UI left it")
    R.noErrors()
end)
