local stub = require("stub")
local R = require("reach")

-- The speech bubbles (Windows/Bubble.lua, BubbleShape.lua, BubbleTalk.lua) on Daylight UI's own chat module: who said it and how, the five
-- looks, their settings, and Daylight UI's bubble back when the look goes off.

local LONG = "Anyone heading to the caves? I need two more for the last quest."
local KINDS = { "say", "yell", "party", "npc", "emote" }

local load = require("bubble_world").load

local function say(event, text, name, guid)
    stub.FireEvent(event, text, name, "", "", "", "", 0, 0, "", 0, 0, guid)
end

-- The game's bubble with text in color c, and Daylight UI's stand-in for it.
local function bubble(CH, text, c)
    local outer = CreateFrame("Frame", nil, UIParent)
    local art = CreateFrame("Frame", nil, outer)
    art.String = art:CreateFontString()
    art.String:SetFont("GameFont", 12, "")
    art.String:SetText(text)
    art.String:SetTextColor(unpack(c or { 1, 1, 1 }))
    stub.SetBubbles({ outer })
    CH.Bubbles.DressAll()
    stub.RunTimers()
    return CH.Bubbles.OverlayOf(outer), outer
end

local function drawn(ns, DUI, f) return ns.Shells.Bubble(DUI.Style.GetShell(f)) end

local function tag(o) return o.tag and o.tag.host:IsShown() and o.name:GetText() or nil end

-- The color the balloon is filled with.
local function ground(o) return R.vc(o.fill.parts[1]) end

-- The color of the shape's part key as the art has it.
local function art(ns, key)
    for _, l in ipairs(ns.Style.BUBBLE.layers) do if l[1] == key then return l[2] end end
end

T.test("speech bubble: a line heard has its speaker's name on a tag in their class's color, in place of Daylight UI's line and tail", function()
    local ns, CH, DUI = load()
    say("CHAT_MSG_SAY", "lol", "Secky-Realm", "Player-MAGE")
    local f = bubble(CH, "lol")
    local o = drawn(ns, DUI, f)
    T.eq(tag(o), "Secky", "the name without its realm")
    R.near(R.vc(o.tag.fill), ns.Style.MaterialPair("class", "MAGE")[1], "a mage's")
    R.near(ground(o), ns.Style.COMIC.paper, "paper")
    R.near({ f.text:GetTextColor() }, ns.Style.COMIC.ink, "dark words")
    T.falsy(f.band:IsShown() or f.tail:IsShown(), "no accent line, and not Daylight UI's tail")
    T.falsy(ns.Shells.Box(DUI.Style.GetShell(f)).back:IsShown(), "no box under it")
    R.noErrors()
end)

T.test("speech bubble: the kind of talk is the event's, or else the color the game gives it", function()
    local ns, CH, DUI = load()
    local cases = {
        { "CHAT_MSG_YELL", { 1, 0.25, 0.25 }, "Yell" }, { "CHAT_MSG_MONSTER_SAY", { 1, 1, 0.62 }, "Npc" },
        { "CHAT_MSG_PARTY_LEADER", { 0.67, 0.67, 1 }, "Paper", true }, { "CHAT_MSG_EMOTE", { 1, 0.5, 0.25 }, "Paper" },
    }
    for i, c in ipairs(cases) do
        for _, heard in ipairs({ true, false }) do
            local text = c[1] .. i .. tostring(heard)
            if heard then say(c[1], text, "Walfrey", "Player-WARRIOR") end
            local o = drawn(ns, DUI, (bubble(CH, text, not heard and c[2] or nil)))
            R.near(ground(o), art(ns, c[3]), text)
            T.eq(tag(o), heard and "Walfrey" or nil, text .. ": a name only when it is known")
            T.eq(o.lines[2].on == true, c[4] == true, text .. ": the party's line")
        end
    end
    R.noErrors()
end)

T.test("speech bubble: two who say the same at once get no name, and one who says it later gets theirs", function()
    local ns, CH, DUI = load()
    say("CHAT_MSG_SAY", "gz", "Milo", "Player-HUNTER")
    say("CHAT_MSG_SAY", "gz", "Aeryn", "Player-SHAMAN")
    local first = bubble(CH, "gz")
    T.eq(tag(drawn(ns, DUI, first)), nil, "whose it is, no one knows")
    say("CHAT_MSG_SAY", "gz", "Milo", "Player-HUNTER")
    T.eq(tag(drawn(ns, DUI, (bubble(CH, "gz")))), "Milo")
    CH.Bubbles.Refresh()
    T.eq(tag(drawn(ns, DUI, first)), nil, "the first keeps what it was drawn with")
end)

T.test("speech bubble: a line the client keeps to itself is not read", function()
    local ns = load()
    local hidden = setmetatable({}, { __index = function() error("read") end })
    local was = _G.issecretvalue
    _G.issecretvalue = function(v) return v == hidden end
    ns.BubbleTalk.Heard("CHAT_MSG_SAY", hidden, hidden, hidden)
    ns.BubbleTalk.Heard("CHAT_MSG_SAY", "plain", hidden, hidden)
    _G.issecretvalue = was
    T.eq(ns.BubbleTalk.Of("plain").name, nil)
    R.noErrors()
end)

-- Whether point x, y lies in polygon pts.
local function inside(pts, x, y)
    local is = false
    for i, p in ipairs(pts) do
        local q = pts[i % #pts + 1]
        if (p[2] > y) ~= (q[2] > y) and x < p[1] + (q[1] - p[1]) * (y - p[2]) / (q[2] - p[2]) then is = not is end
    end
    return is
end

-- Whether two sides of polygon pts that do not meet at a corner cross.
local function tangled(pts)
    local n = #pts
    local function side(a, b, c) return (b[1] - a[1]) * (c[2] - a[2]) - (b[2] - a[2]) * (c[1] - a[1]) end
    for i = 1, n do
        for j = i + 2, n do
            if not (i == 1 and j == n) then
                local a, b, c, d = pts[i], pts[i % n + 1], pts[j], pts[j % n + 1]
                if side(a, b, c) * side(a, b, d) < 0 and side(c, d, a) * side(c, d, b) < 0 then return true end
            end
        end
    end
    return false
end

T.test("bubble shapes: one closed run round the words, down to the tip over the speaker, at every size", function()
    local ns = load()
    for _, form in ipairs({ "balloon", "burst", "parchment", "box", "panel" }) do
        for _, k in ipairs({ 0.5, 1, 2 }) do
            for _, words in ipairs({ { 8, 1 }, { 27, 1 }, { 150, 1 }, { 290, 2 }, { 290, 9 } }) do
                local w, h = words[1] * k, words[2] * 26 * k
                local s = ns.BubbleShape.Of(form, w, h, words[2] == 1, k)
                local what = ("%s, %d by %d at %s"):format(form, w, h, k)
                T.falsy(tangled(s.pts), what .. ": no side crosses another")
                for _, x in ipairs({ -w / 2, w / 2 }) do
                    for _, y in ipairs({ -h / 2, h / 2 }) do T.truthy(inside(s.pts, x, s.mid + y), what .. ": every word lies in it") end
                end
                local low = s.pts[1][2]
                for _, p in ipairs(s.pts) do low = math.max(low, p[2]) end
                if form == "box" then T.truthy(low < -20 * k, what .. ": a caption has no tail")
                else T.truthy(low > -2 * k and low < 0.01, what .. ": the tail reaches the speaker") end
            end
        end
    end
end)

T.test("speech bubble: a picked look is drawn at once on the bubbles there are, each with its own parts, and a color of the words", function()
    local ns, CH, DUI = load()
    local want = { names = { "Paper", 1, true }, shapes = { "Paper", 1 }, balloon = { "Paper", 1 }, lean = { "Dark", 2 }, dark = { "Dark", 2 } }
    say("CHAT_MSG_SAY", LONG, "Ladd", "Player-PALADIN")
    local f = bubble(CH, LONG)
    for look, w in pairs(want) do
        ns.Daylight.SetOwn("bubbles.look", look)
        stub.RunTimers()
        local o = drawn(ns, DUI, f)
        R.near(ground(o), art(ns, w[1]), look)
        T.eq((o.lines[1].on and 1 or 0) + (o.lines[2].on and 1 or 0), w[2], look .. ": its lines")
        T.eq(tag(o), w[3] and "Ladd" or nil, look)
        T.eq(o.shade.parts[1] ~= nil and o.shade.parts[1]:IsShown(), look == "lean", look .. ": a shadow on the leaning panel alone")
    end
    ns.Daylight.SetOwn("bubbles.look", "names")
    ns.Daylight.SetOwn("bubbles.TextSayColor", { 0.1, 0.2, 0.3 })
    stub.RunTimers()
    R.near({ f.text:GetTextColor() }, { 0.1, 0.2, 0.3 }, "other words")
    R.noErrors()
end)

T.test("speech bubble: every look draws every kind of talk", function()
    local ns = load()
    for _, l in ipairs(ns.Style.BUBBLE.looks) do
        ns.Daylight.SetOwn("bubbles.look", l[1])
        for _, kind in ipairs(KINDS) do
            for _, text in ipairs({ "a", "Pull after this one", LONG }) do
                local host = CreateFrame("Frame", nil, UIParent)
                local o = ns.Bubble.New(host, ns.Render.Text(host, "GameFontHighlight"))
                local left, right, up = ns.Bubble.Draw(o, text, { kind = kind, name = "Ladd", class = "PALADIN" }, 22, host, 0)
                T.truthy(left > 20 and right > 20 and up > 40, l[1] .. ", " .. kind .. ", " .. text)
            end
        end
    end
    R.noErrors()
end)

T.test("speech bubble: with the windows' boxes off Daylight UI's is back whole, words too", function()
    local ns, CH, DUI = load()
    local f = bubble(CH, "Hello", { 1, 0.25, 0.25 })
    local o = drawn(ns, DUI, f)
    ns.Daylight.SetOwn("windows.otherOn", false)
    stub.RunTimers()
    T.truthy(f.band:IsShown() and f.tail:IsShown(), "its line and tail")
    T.falsy(o.fill.parts[1]:IsShown() or o.lines[1].on or tag(o), "PinnoUI's away")
    R.near({ f.text:GetTextColor() }, { 1, 0.25, 0.25 }, "the game's color")
    local size = select(2, f.text:GetFont())
    T.eq(size, DUI:Get("Chat", "bubbleSize"), "Daylight UI's size")
    ns.Daylight.SetOwn("windows.otherOn", true)
    stub.RunTimers()
    T.truthy(drawn(ns, DUI, f), "and on again")
    R.noErrors()
end)

T.test("speech bubble: a new one pops up from the speaker, one drawn again stands still", function()
    local ns, CH = load()
    local pops = 0
    local was = ns.Passage.Size
    ns.Passage.Size = function(_, x, y, at)
        pops = pops + 1
        T.truthy(x < 1 and y < 1 and at == "BOTTOM")
    end
    bubble(CH, "Hello")
    T.eq(pops, 1)
    CH.Bubbles.Refresh()
    ns.Shells.Bubbles()
    ns.Passage.Size = was
    T.eq(pops, 1)
end)

T.test("bubbles: the page draws its samples with Daylight UI's chat turned off", function()
    local DUI, ns = stub.LoadPlugin({ module = true })
    T.falsy(DUI:GetModule("Chat"))
    ns.Workspace.Open("chat")
    for i, label in ipairs(ns.Workspace.TabLabels("chat")) do
        if label == "Speech bubbles" then ns.Workspace.SelectTab(i) end
    end
    T.truthy(ns.WorkspaceBubbles.Views())
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)
