local stub = require("stub")
local F = require("first_login")

-- Every page of the first-time setup is drawn, with every topic's pictures, for each way a player gets to it (Setup/Setup.lua,
-- Pictures.lua, Board.lua).

local function walk(ns)
    stub.units.player = { name = "Pinno", class = "WARLOCK", isPlayer = true }
    local Setup, seen = ns.Setup, 0
    local win = Setup.Window()
    if win.page == "cover" then Setup.Go(win.steps[1]) end
    for i, id in ipairs(win.steps) do
        T.eq(win.page, id)
        T.truthy(win.pages[id]:IsShown(), id .. " is shown")
        repeat
            local topic = win.page == "style" and win.pages.style.topic
            if topic then
                seen = seen + 1
                T.truthy(win.pages.style.panes[topic.id]:IsShown(), topic.id .. " is shown")
            end
            if i < #win.steps or topic and topic.id ~= "buttons" then Setup.Turn(1) end
        until not topic or win.page ~= "style" or topic.id == "buttons"
    end
    T.eq(seen, 6, "the topics of the style page")
end

T.test("setup pages: every page is drawn for a player with a profile of their own, to All set", function()
    local _, ns = F.login(F.daylightOnly())
    T.eq(ns.Setup.Window().page, "cover")
    walk(ns)
    ns.Setup.Finish()
    T.eq(ns.Setup.Window().page, "done")
end)

T.test("setup pages: every page is drawn after the guide's one button", function()
    local _, ns = F.login(F.playNow((F.login())))
    walk(ns)
end)

T.test("setup pages: the Round portrait's picture is large with no status icons on it, and the player's own size stays", function()
    local _, ns = F.login(F.daylightOnly())
    stub.units.player = { name = "Pinno", class = "WARLOCK", isPlayer = true }
    local own, made = ns.Portrait.Get("playerSize"), {}
    local new = ns.Player.New
    ns.Player.New = function(o)
        if tostring(o.key):find("%.setup%d+$") then made[#made + 1] = { o, new(o) } return made[#made][2] end
        return new(o)
    end
    ns.Setup.Go("style")
    ns.Player.New = new
    local round = 0
    for _, m in ipairs(made) do
        local o, I = m[1], m[2]
        if o.portraits().player then
            round = round + 1
            T.truthy(o.portraits().playerSize > own, "larger than the frame's own")
            for name, shown in pairs(I.Frame().status.shown) do T.truthy(not shown, name .. " is off") end
            T.truthy(I.InFight(), "the bar is in a fight, as in the other pictures")
        end
    end
    T.eq(round, 1, "one picture has the round portrait")
    T.eq(ns.Portrait.Get("playerSize"), own)
end)

local function click(b) b:GetScript("OnClick")(b, "LeftButton") end

-- At the style page's first topic, by Next alone.
local function atStyle()
    local _, ns = F.login(F.daylightOnly())
    stub.units.player = { name = "Pinno", class = "WARLOCK", isPlayer = true }
    local Setup, win = ns.Setup, ns.Setup.Window()
    Setup.Go("colors")
    Setup.Turn(1)
    Setup.Turn(1)
    T.eq(win.page, "style")
    return ns, win, win.pages.style
end

T.test("setup pages: Next goes through the topics from top to bottom and then on, and Back the same way", function()
    local ns, win, f = atStyle()
    local order = { "face", "group", "map", "threat", "text", "buttons" }
    for i, id in ipairs(order) do
        T.eq(f.topic.id, id)
        T.eq(win.page, "style")
        if i < #order then ns.Setup.Turn(1) end
    end
    ns.Setup.Turn(1)
    T.eq(win.page, "places")
    for i = #order, 1, -1 do
        ns.Setup.Turn(-1)
        T.eq(win.page, "style")
        T.eq(f.topic.id, order[i])
    end
    ns.Setup.Turn(-1)
    T.eq(win.page, "modules")
end)

T.test("setup pages: a topic or a step ahead takes no click before Next has come to it, and one behind does", function()
    local ns, win, f = atStyle()
    local steps = {}
    for _, b in ipairs({ win.row:GetChildren() }) do steps[b.text:GetText()] = b end
    ns.Setup.Turn(1)
    click(f.rows[6])
    T.eq(f.topic.id, "group", "the last topic is not open yet")
    click(steps.Places)
    T.eq(win.page, "style", "nor is the step after")
    click(f.rows[1])
    T.eq(f.topic.id, "face", "back to the first")
    click(f.rows[2])
    T.eq(f.topic.id, "group", "and to where Next had come")
    click(steps.Colors)
    T.eq(win.page, "colors")
    click(steps.Places)
    T.eq(win.page, "colors", "Places stays shut")
    click(steps.Style)
    T.eq(win.page, "style")
end)

T.test("setup pages: Next passes over a topic whose module is not picked, and finishes where there is no Places page", function()
    local ns, win, f = atStyle()
    ns.Setup.Go("modules")
    ns.Answers.SetModule("group", false)
    ns.Answers.SetModule("bars", false)
    ns.Setup.Turn(1)
    T.eq(f.topic.id, "face")
    ns.Setup.Turn(1)
    T.eq(f.topic.id, "map")
    win.steps[4] = nil
    ns.Setup.Refresh()
    local function says(at)
        at = at or win.feet.style
        for _, r in ipairs({ at:GetRegions() }) do
            local text = r.GetText and r:GetText()
            if text == "Next" or text == "Finish" then return text end
        end
        for _, c in ipairs({ at:GetChildren() }) do
            local text = says(c)
            if text then return text end
        end
    end
    T.eq(says(), "Next")
    ns.Setup.Turn(1)
    ns.Setup.Turn(1)
    T.eq(f.topic.id, "text")
    T.eq(says(), "Finish")
    ns.Setup.Turn(1)
    T.eq(win.page, "done")
end)

-- The width of every texture under frame, by its place in the tree.
local function widths(frame, at, out)
    out, at = out or {}, at or ""
    for i, r in ipairs({ frame:GetRegions() }) do out[at .. "r" .. i] = r:GetWidth() end
    for i, c in ipairs({ frame:GetChildren() }) do widths(c, at .. i .. ".", out) end
    return out
end

T.test("setup pages: the frame in a picture stays as it was fitted when its page comes back or the picks go on the screen", function()
    local ns = atStyle()
    ns.Setup.Turn(1)
    for _, option in ipairs({ "eyes", "fight", "always", "round" }) do
        local host = CreateFrame("Frame", nil, UIParent)
        host:SetSize(260, 190)
        host:SetPoint("CENTER")
        local pen = ns.SetupPictures.Draw(host, "frames", 260, 190, { option = option })
        local stage = ({ pen.frame:GetChildren() })[1]
        local before = widths(stage)
        stage:SetScale(0.5)
        host:Hide()
        host:Show()
        ns.Answers.Show(true)
        ns.Answers.Show(false)
        for at, w in pairs(widths(stage)) do T.eq(w, before[at], option .. " " .. at) end
    end
end)
