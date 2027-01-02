local stub = require("stub")
local R = require("reach")

-- The speech bubbles (Windows/Bubble.lua, BubbleShape.lua, BubbleWords.lua, BubbleTalk.lua) on Daylight UI's own chat module: who said it and how, the five
-- looks, their settings, and Daylight UI's bubble back when the look goes off.

local LONG = "Anyone heading to the caves? I need two more for the last quest."
local KINDS = { "say", "yell", "party", "npc", "emote", "whisper" }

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

-- The color of the shade along the edge.
local function shaded(o) return R.vc(o.shade.quads[1]) end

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
    T.eq((select(3, o.name:GetFont())), "SLUG", "turned letters are drawn from their outlines")
    R.near(R.vc(o.tag.fill.parts[1]), ns.Style.MaterialPair("class", "MAGE")[1], "a mage's")
    R.near(ground(o), ns.Style.COMIC.paper, "paper")
    R.near({ o.words:GetTextColor() }, ns.Style.COMIC.ink, "dark words")
    T.eq(o.words:GetText(), "lol", "as they were typed")
    T.falsy(f.band:IsShown() or f.tail:IsShown() or f.text:GetAlpha() > 0, "not Daylight UI's words, accent line and tail")
    T.falsy(ns.Shells.Box(DUI.Style.GetShell(f)).back:IsShown(), "no box under it")
    R.noErrors()
end)

T.test("speech bubble: the kind of talk is the event's, or else the color the game gives it", function()
    local ns, CH, DUI = load()
    local cases = {
        { "CHAT_MSG_YELL", { 1, 0.25, 0.25 }, "Yell", "YellShade" }, { "CHAT_MSG_MONSTER_SAY", { 1, 1, 0.62 }, "Npc", "NpcShade" },
        { "CHAT_MSG_PARTY_LEADER", { 0.67, 0.67, 1 }, "Paper", "Party" }, { "CHAT_MSG_EMOTE", { 1, 0.5, 0.25 }, "Paper", "PaperShade" },
    }
    for i, c in ipairs(cases) do
        for _, heard in ipairs({ true, false }) do
            local text = c[1] .. i .. tostring(heard)
            if heard then say(c[1], text, "Walfrey", "Player-WARRIOR") end
            local o = drawn(ns, DUI, (bubble(CH, text, not heard and c[2] or nil)))
            R.near(ground(o), art(ns, c[3]), text)
            T.eq(tag(o), heard and "Walfrey" or nil, text .. ": a name only when it is known")
            R.near(shaded(o), art(ns, c[4]), text .. ": the shade, blue for the party")
        end
    end
    say("CHAT_MSG_MONSTER_WHISPER", "psst", "Stranger", "Creature-0")
    local o = drawn(ns, DUI, (bubble(CH, "psst")))
    R.near(ground(o), art(ns, "Whisper"), "a creature's whisper")
    T.truthy(o.lines[2].quads[1]:IsShown() and not o.lines[2].quads[2]:IsShown(), "its line is dashed")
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

local FORMS = { "balloon", "whisper", "burst", "parchment", "box", "panel" }

-- Lines of words by their widths in px at 22 px high.
local LINES = { { 8 }, { 27 }, { 150 }, { 290 }, { 200, 230 }, { 180, 260, 170 }, { 250, 330, 380, 400, 370, 320, 260 } }

local function scaled(lines, k)
    local out = {}
    for i, w in ipairs(lines) do out[i] = w * k end
    return out
end

T.test("bubble shapes: one closed run round every line of words, down to the tip over the speaker, at every size", function()
    local ns = load()
    for _, form in ipairs(FORMS) do
        for _, k in ipairs({ 0.5, 1, 2 }) do
            for _, lines in ipairs(LINES) do
                for _, said in ipairs({ "lol", "Ogre at the gate!", "gz", "Fresh bread", "word 1", "word 7", "word 15" }) do
                    local high = 24 * k
                    local s = ns.BubbleShape.Of(form, scaled(lines, k), high, said, k)
                    local what = ("%s, %d lines of %d at %s, %s"):format(form, #lines, lines[1], k, said)
                    T.falsy(tangled(s.pts), what .. ": no side crosses another")
                    for i, w in ipairs(lines) do
                        local y = s.mid + (i - (#lines + 1) / 2) * high
                        for _, x in ipairs({ -w * k / 2, w * k / 2 }) do
                            for _, up in ipairs({ -0.3, 0.3 }) do T.truthy(inside(s.pts, s.x + x, y + up * high), what .. ": line " .. i .. " lies in it") end
                        end
                    end
                    local low = s.pts[1][2]
                    for _, p in ipairs(s.pts) do low = math.max(low, p[2]) end
                    if form == "box" then T.truthy(low < -20 * k, what .. ": a caption has no tail")
                    else T.truthy(low > -4 * k and low < 0.01, what .. ": the tail reaches the speaker") end
                end
            end
        end
    end
end)

T.test("bubble shapes: the same words get the same shape again, other words another", function()
    local Shape = load().BubbleShape
    local function run(said)
        local out = {}
        for _, p in ipairs(Shape.Of("burst", { 150 }, 24, said, 1).pts) do out[#out + 1] = ("%.3f,%.3f"):format(p[1], p[2]) end
        return table.concat(out, " ")
    end
    T.eq(run("Ogre at the gate!"), run("Ogre at the gate!"))
    T.truthy(run("Ogre at the gate!") ~= run("Selling ports"))
end)

-- == The words ==

-- Every letter 10 px wide, the game's marks none.
local function wide(s)
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")
    return 10 * select(2, s:gsub("[^\128-\191]", ""))
end

T.test("bubble words: lines follow a round shape, the first and last no longer than the middle, and keep every word", function()
    local ns = load()
    local said = ns.BubbleWords.Lay(LONG, 24, 3.3, 330, false, wide)
    T.eq((said.text:gsub("\n", " ")), LONG, "nothing added or lost")
    T.eq(#said.widths, 3)
    T.truthy(said.widths[2] >= said.widths[1] and said.widths[2] >= said.widths[3], "the middle one is the longest")
    local i = 0
    for line in said.text:gmatch("[^\n]+") do
        i = i + 1
        T.eq(said.widths[i], wide(line), "each line's own width")
    end
    T.eq(ns.BubbleWords.Lay("lol", 24, 3.3, 330, false, wide).text, "lol")
    T.eq(ns.BubbleWords.Lay("  ", 24, 3.3, 330, false, wide).widths[1], 0, "spaces alone")
end)

T.test("bubble words: a long word is cut between its letters, none of them broken", function()
    local ns = load()
    local text = ("\228\189\160"):rep(80)
    local said = ns.BubbleWords.Lay(text, 24, 3.3, 200, false, wide)
    T.eq((said.text:gsub("\n", "")), text)
    T.truthy(#said.widths > 1, "on several lines")
    for line in said.text:gmatch("[^\n]+") do T.eq(#line % 3, 0, "whole letters") end
end)

T.test("bubble words: capitals reach accents and Russian, and leave links, colors and icons alone", function()
    local ns = load()
    local function caps(s) return ns.BubbleWords.Lay(s, 24, 100, 9999, true, wide).text end
    T.eq(caps("Olé, señor ß"), "OLÉ, SEÑOR ß")
    T.eq(caps("привет, ёж"), "ПРИВЕТ, ЁЖ")
    T.eq(caps("łódź ž"), "ŁÓDŹ Ž")
    local link = "|cffa335ee|Hitem:19019:0|h[Thunderfury, Blessed Blade]|h|r"
    T.eq(caps("wts " .. link .. " pst"), "WTS " .. link .. " PST")
    T.eq(caps("|TInterface\\Icons\\a b:0|t go"), "|TInterface\\Icons\\a b:0|t GO")
end)

-- How far x, y lies past the edge of polygon pts, in px, or 0 in it.
local function past(pts, x, y)
    if inside(pts, x, y) then return 0 end
    local best = math.huge
    for i, p in ipairs(pts) do
        local q = pts[i % #pts + 1]
        local dx, dy = q[1] - p[1], q[2] - p[2]
        local t = math.max(0, math.min(1, ((x - p[1]) * dx + (y - p[2]) * dy) / math.max(dx * dx + dy * dy, 1e-9)))
        best = math.min(best, math.sqrt((x - p[1] - dx * t) ^ 2 + (y - p[2] - dy * t) ^ 2))
    end
    return best
end

-- Whether x, y lies in quad q, in Render.Quad's order.
local function covers(q, x, y) return inside({ q[1], q[3], q[4], q[2] }, x, y) end

T.test("speech bubble: its color stays inside its ink line and leaves no hole, a yell's between its spikes too", function()
    local ns = load()
    local was, quads = ns.Render.Quad, {}
    ns.Render.Quad = function(t, at, pts, unit) quads[#quads + 1] = pts return was(t, at, pts, unit) end
    for _, form in ipairs(FORMS) do
        for _, lines in ipairs(LINES) do
            quads = {}
            local host = CreateFrame("Frame", nil, UIParent)
            local pts = ns.BubbleShape.Of(form, lines, 24, "Ogre at the gate!", 1).pts
            ns.Render.FanPaint(ns.Render.Fan(host), host, pts, { 1, 1, 1 }, 1)
            local what = ("%s, %d lines of %d"):format(form, #lines, lines[1])
            local far, holes, l, r, t, b = 0, 0, 0, 0, 0, 0
            for _, q in ipairs(quads) do
                for i = 0, 4 do
                    for j = 0, 4 do
                        local u, v = i / 4, j / 4
                        local function on(k) return (q[1][k] * (1 - u) + q[3][k] * u) * (1 - v) + (q[2][k] * (1 - u) + q[4][k] * u) * v end
                        far = math.max(far, past(pts, on(1), on(2)))
                    end
                end
            end
            T.truthy(far < 1.1, what .. ": color " .. far .. " px past the edge, under the line")
            for _, p in ipairs(pts) do l, r, t, b = math.min(l, p[1]), math.max(r, p[1]), math.min(t, p[2]), math.max(b, p[2]) end
            for x = l + 0.37, r, 3 do
                for y = t + 0.41, b, 3 do
                    if inside(pts, x, y) then
                        local hit = false
                        for _, q in ipairs(quads) do if covers(q, x, y) then hit = true break end end
                        if not hit then holes = holes + 1 end
                    end
                end
            end
            T.eq(holes, 0, what .. ": no hole")
        end
    end
    ns.Render.Quad = was
end)

T.test("speech bubble: the shade stays in the shape, and the brush line is thin at the upper left and heavy at the lower right", function()
    local ns = load()
    local S = ns.Style.BUBBLE
    for _, form in ipairs(FORMS) do
        for _, lines in ipairs(LINES) do
            local pts = ns.BubbleShape.Of(form, lines, 24, "Fresh bread", 1).pts
            local what, far = ("%s, %d lines of %d"):format(form, #lines, lines[1]), 0
            for _, q in ipairs(ns.Construct.ShadeRing(pts, S.party[1], S.party[2], 0)) do
                for _, p in ipairs(q) do if type(p) == "table" then far = math.max(far, past(pts, p[1], p[2])) end end
            end
            T.truthy(far < 0.1, what .. ": shade " .. far .. " px past the edge")
        end
    end
    local square = { { 0, 0 }, { 100, 0 }, { 100, 50 }, { 0, 50 }, heavy = S.heavy }
    local ring = ns.Construct.InkRing(square, 0, S.line)
    local function thick(i, k) return math.abs((ring[i][1][k] + ring[i][2][k]) / 2 - (ring[i][4][k] + ring[i][3][k]) / 2) end
    T.truthy(thick(3, 2) > thick(1, 2) + 1, "the foot is heavier than the top")
    T.truthy(thick(2, 1) > thick(4, 1) + 1, "the right side than the left")
end)

T.test("speech bubble: a yell is in capitals in the shouting letters, the rest as typed, all in capitals with the switch on", function()
    local ns, CH, DUI = load()
    local fonts = ns.Media.Fonts
    say("CHAT_MSG_YELL", "Run now", "Walfrey", "Player-WARRIOR")
    local o = drawn(ns, DUI, (bubble(CH, "Run now")))
    T.eq((o.words:GetText():gsub("\n", " ")), "RUN NOW")
    T.eq((o.words:GetFont()), fonts.Bangers400)
    say("CHAT_MSG_SAY", "Hello", "Walfrey", "Player-WARRIOR")
    local f = bubble(CH, "Hello")
    o = drawn(ns, DUI, f)
    T.eq(o.words:GetText(), "Hello")
    T.eq((o.words:GetFont()), fonts.BalsamiqSans700Italic)
    ns.Daylight.SetOwn("bubbles.capitals", true)
    stub.RunTimers()
    T.eq(o.words:GetText(), "HELLO")
    T.eq(f.text:GetText(), "Hello", "Daylight UI's own words stay as they are")
    R.noErrors()
end)

T.test("speech bubble: a picked look is drawn at once on the bubbles there are, each with its own parts, and a color of the words", function()
    local ns, CH, DUI = load()
    local want = { names = { "Paper", 1, true }, shapes = { "Paper", 1 }, balloon = { "Paper", 1 }, lean = { "Dark", 2 },
        dark = { "Dark", 2 } }
    say("CHAT_MSG_SAY", LONG, "Ladd", "Player-PALADIN")
    local f = bubble(CH, LONG)
    for look, w in pairs(want) do
        ns.Daylight.SetOwn("bubbles.look", look)
        stub.RunTimers()
        local o = drawn(ns, DUI, f)
        R.near(ground(o), art(ns, w[1]), look)
        T.eq((o.lines[1].on and 1 or 0) + (o.lines[2].on and 1 or 0), w[2], look .. ": its lines")
        T.eq(tag(o), w[3] and "Ladd" or nil, look)
        T.eq(o.low.parts[1] ~= nil and o.low.parts[1]:IsShown(), look == "lean", look .. ": a shadow on the leaning panel alone")
    end
    ns.Daylight.SetOwn("bubbles.look", "names")
    ns.Daylight.SetOwn("bubbles.TextSayColor", { 0.1, 0.2, 0.3 })
    stub.RunTimers()
    R.near({ drawn(ns, DUI, f).words:GetTextColor() }, { 0.1, 0.2, 0.3 }, "other words")
    R.noErrors()
end)

T.test("speech bubble: every look draws every kind of talk", function()
    local ns = load()
    for _, l in ipairs(ns.Style.BUBBLE.looks) do
        ns.Daylight.SetOwn("bubbles.look", l[1])
        for _, kind in ipairs(KINDS) do
            for _, text in ipairs({ "a", "Pull after this one", LONG }) do
                local host = CreateFrame("Frame", nil, UIParent)
                local o = ns.Bubble.New(host)
                local left, right, up = ns.Bubble.Draw(o, text, { kind = kind, name = "Ladd", class = "PALADIN" }, 22, host, 0)
                T.truthy(left > 0 and right > 0 and left + right > 30 and up > 40, l[1] .. ", " .. kind .. ", " .. text)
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
    T.truthy(f.band:IsShown() and f.tail:IsShown() and f.text:GetAlpha() == 1, "its words, line and tail")
    T.falsy(o.fill.parts[1]:IsShown() or o.lines[1].on or o.shade.on or o.words:GetText() ~= "" or tag(o), "PenUltimate UI's away")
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
    local was = ns.Passage.Grow
    ns.Passage.Grow = function(_, share, at)
        pops = pops + 1
        T.truthy(share < 1 and at == "BOTTOM")
    end
    bubble(CH, "Hello")
    T.eq(pops, 1)
    CH.Bubbles.Refresh()
    ns.Shells.Bubbles()
    ns.Passage.Grow = was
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
