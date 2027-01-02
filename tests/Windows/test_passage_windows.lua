local stub = require("stub")
local C = require("controls_world")
local R = require("reach")

-- PenUltimate UI's own windows, lists and hover lights come and go eased (Passage.lua), and what the player does mid-way counts at once.

local function timed(name, body)
    T.test(name, function()
        stub.timeAnimations = true
        local ok, why = pcall(body)
        stub.timeAnimations = nil
        if not ok then error(why, 0) end
    end)
end

local function pass(seconds)
    stub.Advance(seconds)
    stub.RunTimers()
end

-- One frame of dt seconds for every frame that has something to run.
local function frame(dt)
    local f, due = EnumerateFrames(), {}
    while f do
        if f:GetScript("OnUpdate") and f:IsVisible() then due[#due + 1] = f end
        f = EnumerateFrames(f)
    end
    for _, g in ipairs(due) do if g:GetScript("OnUpdate") then stub.RunOnUpdate(g, dt) end end
end

local function plugin()
    local _, ns = stub.LoadPlugin({ module = true })
    return ns
end

local function opened()
    local ns = plugin()
    ns.Workspace.Open()
    for _ = 1, 10 do
        frame(0.02)
        pass(0.1)
    end
    return ns, ns.Workspace.Window()
end

timed("passage windows: a frame called back mid-way goes on from the alpha it has", function()
    local ns = plugin()
    local f = CreateFrame("Frame", nil, UIParent)
    ns.Passage.Frame(f, false)
    stub.Advance(0.1)
    local at = stub.AnimatedAlpha(f)
    T.truthy(at > 0.1 and at < 0.95, "mid-way: " .. at)
    ns.Passage.Frame(f, true)
    local from = stub.AnimatedAlpha(f)
    T.truthy(from > 0.1 and from < 0.95, "no jump to nothing: " .. from)
    pass(1)
    T.eq(stub.AnimatedAlpha(f), 1, "whole again")
    T.truthy(f:IsShown())
end)

timed("passage windows: a light eases both ways and nothing runs once it is there", function()
    local ns = plugin()
    local key, seen = {}, {}
    local function paint(_, share) seen[#seen + 1] = share end
    ns.Passage.Light(key, true, paint)
    T.eq(#seen, 0, "nothing at once")
    frame(0.03)
    T.truthy(seen[1] > 0 and seen[1] < 1, "on its way")
    ns.Passage.Light(key, false, paint)
    frame(0.03)
    T.truthy(seen[2] > 0 and seen[2] < seen[1], "back from where it was")
    for _ = 1, 10 do frame(0.03) end
    T.eq(seen[#seen], 0, "dark")
    local n = #seen
    frame(0.03)
    T.eq(#seen, n, "and at rest")
end)

timed("passage windows: Settings fades in and out; its key brings it back mid-way, and Escape closes it again", function()
    local ns, win = opened()
    local Workspace, f = ns.Workspace, win.p.frame
    T.eq(stub.AnimatedAlpha(f), 1, "open")
    Workspace.Toggle()
    T.truthy(f:IsShown(), "still seen")
    T.falsy(Workspace.IsOpen(), "but closed")
    T.falsy(win.esc:IsShown(), "and Escape is the game's")
    stub.Advance(0.05)
    Workspace.Toggle()
    T.truthy(Workspace.IsOpen(), "the second press opens it")
    pass(1)
    T.truthy(f:IsShown() and stub.AnimatedAlpha(f) == 1, "and it stays")
    T.truthy(win.esc:IsShown(), "Escape is its own")
    Workspace.Escape()
    T.falsy(Workspace.IsOpen())
    pass(1)
    T.falsy(f:IsShown(), "gone")
    Workspace.Open()
    T.truthy(stub.AnimatedAlpha(f) < 0.1, "nothing at once: " .. stub.AnimatedAlpha(f))
end)

timed("passage windows: a section's page fades out where it stood while the next fades in", function()
    local ns, win = opened()
    local old = win.page.child
    T.truthy(ns.Workspace.SelectTab(2))
    local new = win.page.child
    T.truthy(old ~= new and old:IsVisible() and new:IsVisible(), "both seen")
    T.truthy(old:GetParent() ~= win.scroll and win.scroll:GetScrollChild() == new)
    pass(1)
    T.falsy(old:IsShown(), "the old one is gone")
    T.eq(old:GetParent(), win.scroll, "and back in its place")
    T.truthy(ns.Workspace.SelectTab(1))
    T.eq(win.scroll:GetScrollChild(), old)
    T.truthy(ns.Workspace.SelectTab(2))
    T.truthy(new:IsVisible(), "back before it was gone")
    pass(1)
    T.truthy(new:IsVisible() and not old:IsShown())
    T.eq(stub.AnimatedAlpha(new), 1)
end)

timed("passage windows: every page, picked fast or slowly, and a search leave one page and one preview, whole", function()
    local ns, win = opened()
    local function settled(what)
        for _ = 1, 8 do
            frame(0.05)
            pass(0.15)
        end
        local pages, worlds = 0, 0
        for _, c in ipairs({ win.scroll:GetChildren() }) do if c.__type == "Frame" and c:IsShown() then pages = pages + 1 end end
        for _, w in pairs(win.fits) do if w.frame:IsShown() and w ~= win.ahead then worlds = worlds + 1 end end
        T.eq(pages, 1, what .. ": pages")
        T.eq(worlds, 1, what .. ": previews")
        T.truthy(win.child:IsVisible() and win.world.frame:IsVisible(), what .. ": both in sight")
        T.eq(stub.AnimatedAlpha(win.child) * win.scroll:GetAlpha(), 1, what .. ": the page whole")
        T.truthy(win.world.frame:GetAlpha() >= ns.Workspace.OFF.alpha, what .. ": the preview seen")
        T.falsy(win.ghost and win.ghost:IsShown(), what .. ": no ghost")
    end
    local ids = { "chat", "xpbar", "meters", "player", "threat" }
    for _, id in ipairs(ids) do
        if ns.Workspace.Pick(id) then settled(id) end
    end
    for _, id in ipairs(ids) do ns.Workspace.Pick(id) end
    settled("fast")
    win.search:Query("width")
    T.eq(win.child, win.search.child)
    settled("search")
    win.search:Clear()
    settled("cleared")
    R.noErrors()
end)

timed("passage windows: a list fades out, belongs to nobody meanwhile, and its field opens it again", function()
    local ns = plugin()
    local picked = "a"
    local d = ns.Controls.Dropdown(CreateFrame("Frame", nil, UIParent), { label = "Pick", get = function() return picked end,
        set = function(v) picked = v end, choices = function() return { { "a", "Alpha" }, { "b", "Beta" } } end })
    d:Layout(0, 0, 180, 1)
    d.hit:GetScript("OnClick")(d.hit)
    for _ = 1, 20 do frame(0.05) end
    local list = _G.PenUltimateUIDropdownList
    T.truthy(ns.Controls.PopupShown())
    ns.Controls.ClosePopup()
    T.truthy(list:IsShown() and not ns.Controls.PopupShown(), "closed and still seen")
    list.buttons[2]:GetScript("OnClick")(list.buttons[2])
    T.eq(picked, "a", "a row on its way out picks nothing")
    d.hit:GetScript("OnClick")(d.hit)
    pass(1)
    T.truthy(list:IsShown() and ns.Controls.PopupShown(), "open again")
    ns.Controls.ClosePopup()
    pass(1)
    T.falsy(list:IsShown())
end)

timed("passage windows: a control lights by steps under the pointer", function()
    local ns = plugin()
    local c = ns.Controls.Button(CreateFrame("Frame", nil, UIParent), { label = "Go", run = function() end })
    c:Layout(0, 0, 80, 1)
    c.hit:GetScript("OnEnter")(c.hit)
    T.falsy((c.light or 0) > 0, "not at once")
    frame(0.03)
    T.truthy(c.light > 0 and c.light < 1)
    for _ = 1, 10 do frame(0.03) end
    T.eq(c.light, 1)
    c.hit:GetScript("OnLeave")(c.hit)
    frame(0.03)
    T.truthy(c.light > 0 and c.light < 1, "and back by steps")
end)

timed("passage windows: a dressed dropdown's line lights by steps", function()
    local DUI, ns = C.load()
    local b = C.owned(DUI, C.room(ns))
    stub.RunTimers()
    local r = ns.WindowControls.Of(b)
    b:GetScript("OnEnter")(b)
    T.falsy(C.lit(r.view, "hotT"), "not at once")
    frame(0.03)
    local part = C.drawn(r.view, "hotT")[6]
    for _ = 1, 10 do frame(0.03) end
    T.truthy(part > 0 and part < C.drawn(r.view, "hotT")[6], "on its way, then whole")
    b:GetScript("OnLeave")(b)
    for _ = 1, 10 do frame(0.03) end
    T.falsy(C.lit(r.view, "hotT"))
end)

timed("passage windows: a control in sight eases between live and gray, and one out of sight changes at once", function()
    local ns = plugin()
    local parent = CreateFrame("Frame", nil, UIParent)
    local off = true
    local c = ns.Controls.Swatch(parent, { label = "Custom border color", get = function() return { 0, 0, 0 } end, set = function() end,
        disabled = function() return off end })
    c.font = "general"
    c:Layout(0, 0, 300, 1)
    local ink, card = ns.Style.SHELL.text[1], ns.Style.SHEET.raised[1]
    local function share() return ((c.label:GetTextColor()) - card) / (ink - card) end
    T.near(share(), 0.4, 1e-6, "gray from the start, with no fade")
    off = false
    c:Refresh()
    T.near(share(), 0.4, 1e-6, "no jump")
    frame(0.03)
    T.truthy(share() > 0.41 and share() < 0.99, "on its way: " .. share())
    for _ = 1, 10 do frame(0.03) end
    T.near(share(), 1, 1e-6)
    c.frame:Hide()
    off = true
    c:Refresh()
    T.near(share(), 0.4, 1e-6, "out of sight")
end)
