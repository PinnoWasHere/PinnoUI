local stub = require("stub")
local F = require("first_login")

-- Every page of the first-time setup is drawn, with every topic's pictures, for each way a player gets to it (Setup/Setup.lua,
-- Pictures.lua, Samples.lua, Board.lua).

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

local function drawn(mark)
    for _, t in ipairs(mark) do if t:IsShown() then return true end end
    return false
end

T.test("setup pages: a step has its check only once it is behind, and a topic once Next went past it or something was picked there", function()
    local ns, win, f = atStyle()
    local steps = {}
    for _, b in ipairs({ win.row:GetChildren() }) do steps[b.text:GetText()] = b.mark end
    T.truthy(drawn(steps.Colors) and drawn(steps.Modules), "the two behind")
    T.truthy(not drawn(steps.Style) and not drawn(steps.Places), "not the one shown, nor the one ahead")
    ns.Setup.Go("colors")
    for name, mark in pairs(steps) do T.truthy(not drawn(mark), name .. " has none on the first page") end
    ns.Setup.Go("style")
    for i, row in ipairs(f.rows) do T.truthy(not drawn(row.mark), "topic " .. i .. " has none yet") end
    click(f.panes.face.tiles.always)
    T.truthy(drawn(f.rows[1].mark), "picked")
    ns.Setup.Turn(1)
    ns.Setup.Turn(1)
    T.truthy(drawn(f.rows[2].mark), "gone past")
    T.truthy(not drawn(f.rows[3].mark), "not the one shown")
end)

-- Goes on by dt s for all that shows under frame.
local function play(frame, dt)
    if not frame:IsShown() then return end
    local run = frame:GetScript("OnUpdate")
    if run then run(frame, dt) end
    for _, c in ipairs({ frame:GetChildren() }) do play(c, dt) end
end

-- The style page at topic id, with every call of owner[name] from then on in the list it answers.
local function spied(id, owner, name)
    local ns, win, f = atStyle()
    local at, calls = owner(ns), {}
    local real = at[name]
    at[name] = function(...)
        calls[#calls + 1] = { ... }
        return real(...)
    end
    while f.topic.id ~= id do ns.Setup.Turn(1) end
    return ns, f, calls, function() at[name] = real end
end

T.test("setup pages: the samples' outer lines are wide enough to show at half size, and the live ones keep their width", function()
    local ns, _, calls, back = spied("map", function(ns) return ns.Render end, "BoxPrintLay")
    local real = ns.Links.Global
    ns.Links.Global = function(key)
        if key == "panel.keylineSize" then return 1 end
        return real(key)
    end
    ns.Setup.Turn(1)
    local lines = 0
    for _, call in ipairs(calls) do
        if call[3] and call[3].size > 0 then
            lines = lines + 1
            T.truthy(call[3].size >= 3, "a sample's outer line is " .. call[3].size .. " px")
        end
    end
    T.truthy(lines > 0, "a sample has an outer line")
    T.eq(ns.Links.Keyline().size, 1, "a live window's line")
    ns.Links.Global = real
    back()
end)

T.test("setup pages: with Daylight UI's info panel off, the map's pictures are drawn without its texts, and the page says why", function()
    for _, off in ipairs({ false, true }) do
        local DUI, ns = F.login(F.daylightOnly())
        stub.units.player = { name = "Pinno", class = "WARLOCK", isPlayer = true }
        local get, lists, meters, strips = DUI.GetModule, 0, 0, 0
        if off then
            DUI.GetModule = function(self, name)
                if name ~= "InfoPanel" then return get(self, name) end
            end
        end
        local function counted(owner, name, add)
            local real = owner[name]
            owner[name] = function(...)
                add()
                return real(...)
            end
        end
        counted(ns.WindowPreview, "NewList", function() lists = lists + 1 end)
        counted(ns.WorkspaceMeter, "DrawSample", function() meters = meters + 1 end)
        counted(ns.Minimap, "DressSample", function() strips = strips + 1 end)
        local win = ns.Setup.Window()
        ns.Setup.Go("style")
        while win.pages.style.topic.id ~= "map" do ns.Setup.Turn(1) end
        T.eq(lists, 4, "a quest list in each picture")
        T.eq(meters, 4, "a meter in each picture")
        T.eq(strips, off and 0 or 4, "a strip of texts in each picture")
        local said = false
        for _, r in ipairs({ win.pages.style.panes.map:GetRegions() }) do
            said = said or r.GetText and r:GetText() == "The map and meter show once Daylight UI's info panel is on."
        end
        T.eq(said, off, "the page says that the info panel is off")
        DUI.GetModule = get
    end
end)

T.test("setup pages: the threat window and the meter's drawer slide in and out through the live placement", function()
    for _, c in ipairs({ { "threat", function(ns) return ns.Threat end, "PlaceSlide", 7 }, { "map", function(ns) return ns.Column end, "PlaceDrawer", 5 } }) do
        local ns, f, calls, back = spied(c[1], c[2], c[3])
        T.truthy(#calls > 0, c[1] .. " is placed as it is drawn")
        T.eq(calls[1][c[4]], 1, c[1] .. " starts out")
        local still = #calls
        ns.Passage.Moves = function() return false end
        for _ = 1, 40 do play(f.panes[c[1]], 0.1) end
        T.eq(#calls, still, c[1] .. " stands still with motion off")
        ns.Passage.Moves = function() return true end
        for _ = 1, 80 do play(f.panes[c[1]], 0.05) end
        local least, between = 1, false
        for _, call in ipairs(calls) do
            least = math.min(least, call[c[4]])
            between = between or call[c[4]] > 0 and call[c[4]] < 1
        end
        T.eq(least, 0, c[1] .. " slides all the way in")
        T.truthy(between, c[1] .. " and is seen on its way")
        back()
    end
end)

T.test("setup pages: each look of the action bars is drawn by the live keys in that look", function()
    local ns, _, calls, back = spied("buttons", function(ns) return ns.Daylight.ActionBars end, "DrawSample")
    T.eq(#calls, 4)
    for i, style in ipairs({ "lean", "page", "cut", "plain" }) do
        local _, keys = ns.ActionBars.Keys(style)
        T.eq(calls[i][5] and calls[i][5].shape, keys and keys.shape, style)
    end
    back()
end)

-- Whether frame f is placed on the screen, by its first point and those of the frames it hangs on. The client gives one that is not no size.
local function placed(f)
    while f and f ~= UIParent do
        local point, on = f:GetPoint(1)
        if not point then return false end
        f = on or f:GetParent()
    end
    return true
end

T.test("setup pages: the Comic page sample has a place before its frame is drawn, so the frame has the page's size", function()
    local ns, win, f = atStyle()
    local real, framed, loose = ns.ActionBars.PaintSample, 0, 0
    ns.ActionBars.PaintSample = function(panel, token, style)
        framed = framed + 1
        if not placed(panel) then loose = loose + 1 end
        return real(panel, token, style)
    end
    while f.topic.id ~= "buttons" do ns.Setup.Turn(1) end
    T.truthy(win.pages.style.panes.buttons.tiles.page, "the page has its card")
    T.eq(framed, 1, "one look has a page")
    T.eq(loose, 0, "and it is placed by then")
    ns.ActionBars.PaintSample = real
end)

T.test("setup pages: with Daylight UI's action bars off, each look is drawn by PinnoUI's own code, and the page says why", function()
    for _, off in ipairs({ false, true }) do
        local DUI, ns = F.login(F.daylightOnly())
        stub.units.player = { name = "Pinno", class = "WARLOCK", isPlayer = true }
        local get, dressed, framed = DUI.GetModule, {}, 0
        if off then
            DUI.GetModule = function(self, name)
                if name ~= "ActionBars" then return get(self, name) end
            end
        end
        local win = ns.Setup.Window()
        ns.Setup.Go("style")
        while win.pages.style.topic.id ~= "text" do ns.Setup.Turn(1) end
        local dress, paint = ns.ActionKeys.Dress, ns.ActionBars.PaintSample
        ns.ActionKeys.Dress = function(b, o, K, ...)
            if K.shape then dressed[K.shape] = (dressed[K.shape] or 0) + 1 end
            return dress(b, o, K, ...)
        end
        ns.ActionBars.PaintSample = function(...)
            framed = framed + 1
            return paint(...)
        end
        ns.Setup.Turn(1)
        T.eq(win.pages.style.topic.id, "buttons")
        T.eq(dressed.lean, 8, "leaning keys")
        T.eq(dressed.cut, 8, "cut corners")
        T.eq(framed, 1, "the comic page's frame")
        for id, tile in pairs(win.pages.style.panes.buttons.tiles) do
            T.truthy(#{ tile.picture:GetChildren() } > 0, id .. " has a picture")
        end
        local said = false
        for _, r in ipairs({ win.pages.style.panes.buttons:GetRegions() }) do
            said = said or r.GetText and r:GetText() == "Your buttons wear these once Daylight UI's action bars are on."
        end
        T.eq(said, off, "the page says that the action bars are off")
        ns.ActionKeys.Dress, ns.ActionBars.PaintSample, DUI.GetModule = dress, paint, get
    end
end)

T.test("setup pages: combat text plays on cards as tall as the page, in each card's look", function()
    local ns, f, views, back = spied("text", function(ns) return ns.CombatText end, "New")
    local pane, looks = f.panes.text, {}
    T.eq(#views, 3)
    for id, tile in pairs(pane.tiles) do
        T.eq(tile.h, pane.h, id .. " is as tall as the page")
        looks[id] = true
    end
    T.truthy(looks.ink and looks.tags and looks.bursts)

    -- The view's own clock is its host's first child; the lines and their streams come after it.

    T.truthy(#{ views[1][1]:GetChildren() } > 1, "numbers stand there at once")
    back()
end)
