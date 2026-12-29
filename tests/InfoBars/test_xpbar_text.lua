local stub = require("stub")
local H = require("pu_harness")

-- The experience bar's text colors (docs/tasks/lane-look-xptext.yaml): each text reads on every fill
-- it lies on, cut exactly at the fills' edges, on the live bar as it glides and in reputation mode.
-- What a text lies on is worked out here from the drawn list, pixel by pixel, apart from XPText.lua.

local function load(o)
    o = o or {}
    _G.UnitXP = function() return o.xp or 600 end
    _G.UnitXPMax = function() return 1000 end
    _G.GetXPExhaustion = function() return o.rested end
    _G.UnitLevel = function() return o.level or 30 end
    _G.GetMaxPlayerLevel = function() return 60 end
    _G.C_QuestLog, _G.GetQuestLogRewardXP = nil, nil
    local _, ns = stub.LoadPlugin({ module = true, infopanel = true, before = function()
        stub.SetUnits({ player = { class = o.class or "ROGUE", isPlayer = true } })
    end })
    ns.XPBar.DEFAULTS.look = "current"
    ns.XPBar.Layout()
    for k, v in pairs(o.set or {}) do T.truthy(ns.XPBar.Set(k, v), k) end
    return ns, ns.XPBar.Bar()
end

local PAINT = { ["xp:track"] = 1, ["xp:rested"] = 2, ["xp:banked"] = 3, ["xp:earned"] = 4, ["xp:earnedTop"] = 4, ["xp:earnedBottom"] = 4 }

-- The color drawn at (x, y) px, and the piece it is of. The border's px count as the piece beside them.
local function ground(list, W, H, x, y)
    local rim = list.rim or 0
    x, y = math.max(rim + 0.01, math.min(W - rim - 0.01, x)), math.max(rim + 0.01, math.min(H - rim - 0.01, y))
    local top
    for _, it in ipairs(list) do
        if PAINT[it.key] and x >= it.x and x < it.x + it.w and y >= it.y and y < it.y + it.h
            and (not top or PAINT[it.key] > PAINT[top.key]) then top = it end
    end
    local g, C = top.grad, list.colors
    if not g then return C[top.tint.a], top.key end
    local k = g[1] == "VERTICAL" and 1 - (y - top.y) / top.h or (x - top.x) / top.w
    local a, b, out = C[g.from], C[g.to], {}
    for i = 1, 3 do out[i] = a[i] + (b[i] - a[i]) * k end
    return out, top.key
end

-- The strings text fs shows and the px box each is clipped to, from the drawn frames' own points.
local function shown(ns, fs, face)
    local zones = ns.Render.TextSplitState(fs).zones or {}
    if #zones == 0 then return { { text = fs, x0 = -1e4, x1 = 1e4, y0 = -1e4, y1 = 1e4 } } end
    local out, px = {}, ns.Geometry.Px(face.view.layer, 1)
    for i, z in ipairs(zones) do
        local _, _, _, l, t = z.frame:GetPoint(1)
        local _, _, _, r, b = z.frame:GetPoint(2)
        T.truthy(rawget(z.frame, "__clips"), "the frame clips")
        T.eq(z.text:GetParent(), z.frame, "its string is in it")
        T.eq(z.text:GetText(), fs:GetText(), "the same text")
        T.truthy(z.text:IsShown(), "shown")
        local o = face.origin or { x = 0, y = 0 }
        out[i] = { text = z.text, x0 = l / px + o.x, x1 = r / px + o.x, y0 = -t / px + o.y, y1 = -b / px + o.y }
    end
    return out
end

local FIELD = { level = "left", percent = "center", tag = "right" }

-- For each px column of text name on face at two heights: the ink there against the ground there. Every
-- place is in exactly one zone. Returns the worst contrast.
local function worst(ns, face, name)
    local fs = face[FIELD[name]]
    if not fs:IsShown() then return 21 end
    local w = fs:GetStringWidth() / ns.Geometry.Px(face.frame, 1)
    local _, _, _, at = fs:GetPoint(1)
    at = at / ns.Geometry.Px(face.frame, 1)
    local x0 = name == "level" and at or name == "tag" and at - w or at - w / 2
    local strings, low = shown(ns, fs, face), 21
    for x = math.ceil(x0), math.floor(x0 + w) - 1 do
        for _, y in ipairs({ face.h * 0.4 + 0.3, face.h * 0.6 + 0.3 }) do
            local ink, n = nil, 0
            for _, s in ipairs(strings) do
                if x + 0.5 >= s.x0 and x + 0.5 < s.x1 and y >= s.y0 and y < s.y1 then
                    ink, n = { s.text:GetTextColor() }, n + 1
                end
            end
            T.eq(n, 1, name .. " drawn once at " .. x)
            low = math.min(low, ns.Style.Contrast(ink, (ground(face.list, face.w, face.h, x + 0.5, y))))
        end
    end
    return low
end

-- Draws face with a read of these shares of 10000 and returns the worst contrast of each text.
local function draw(ns, face, st, d)
    d = { value = d.e, max = 10000, rested = d.r or 0, banked = d.q or 0, known = not d.rep, level = 30, label = d.rep or "Level 30",
        rep = d.rep and true, color = d.color }
    local c = ns.XPBar.Colors(d, st)
    face.w, face.h = 440, 20
    ns.XPBar.LayFace(face, st, 1)
    ns.XPBar.DrawFace(face, ns.XPBar.Snapshot(d), d, st, c, ns.XPBar.Palette(c, st))
    return math.min(worst(ns, face, "level"), worst(ns, face, "percent"), worst(ns, face, "tag"))
end

local function settings(ns, o)
    local s = {}
    for k, v in pairs(o) do s[k] = v end
    return ns.Layout.Fill(s, ns.XPBar.DEFAULTS, ns.XPBar.FOLLOW)
end

local CLASSES = { "DRUID", "SHAMAN", "MAGE", "PALADIN", "ROGUE", "WARRIOR", "WARLOCK", "PRIEST", "HUNTER" }

-- == Ink ==

T.test("xp text ink: every fill color has an ink at 4.5:1 or more, both ends of each", function()
    local ns = load()
    local S = ns.Style
    local light = S.PANEL.text
    local function reads(c, what)
        T.truthy(S.Contrast(S.InkOn({ c }, { S.DarkInk(c), 0 }, { light, 1 }), c) >= 4.5, what)
        T.truthy(S.Contrast(S.InkOn({ c }, { light, 1 }, { S.DarkInk(c), 0 }), c) >= 4.5, what .. " as a track")
    end
    local st = settings(ns, {})
    for _, class in ipairs(CLASSES) do
        for n = 1, 2 do reads(S.M028.classes[class][n], class .. n) end
    end
    for _, mode in ipairs({ "blue", "ivory", "accent" }) do
        st.color = mode
        for name, pair in pairs(ns.XPBar.Colors(nil, st).pairs) do
            for n = 1, 2 do reads({ pair[n][1] / 255, pair[n][2] / 255, pair[n][3] / 255 }, mode .. " " .. name .. n) end
        end
    end
    for r = 0, 4 do for g = 0, 4 do for b = 0, 4 do reads({ r / 4, g / 4, b / 4 }, ("custom %d %d %d"):format(r, g, b)) end end end
end)

T.test("xp text ink: dark in the fill's own color where that reads, moved no further than it must", function()
    local ns = load()
    local S, light = ns.Style, ns.Style.PANEL.text
    local rogue, dark = S.M028.classes.ROGUE, S.DarkInk(S.M028.classes.ROGUE[2])
    T.deq(S.InkOn(rogue, { dark, 0 }, { light, 1 }), dark, "yellow keeps the Player's ink")
    local navy = { 0.05, 0.05, 0.3 }
    T.deq(S.InkOn({ navy }, { S.DarkInk(navy), 0 }, { light, 1 }), light, "a dark fill takes the light text")
end)

-- == The drawn bar ==

-- A gradient that passes through the middle tones under one text has places black and white each reach
-- less than 4.5:1 on, so one ink there stands at 3.5:1 at the least.
local FLOOR = 3.5

T.test("xp text drawn: on every fill color, at every fill, in every lane mode and look, each text reads", function()
    local cases = { ROGUE = { { color = "class" }, { color = "blue" }, { color = "ivory" }, { color = "custom", customColor = { 1, 1, 1 } },
        { color = "custom", customColor = { 0.05, 0.05, 0.3 } }, { color = "class", lanes = "overlap" }, { color = "class", lanes = "split" },
        { look = "classic", color = "class" }, { look = "classic", color = "class", intensity = 300 }, { trackColor = { 1, 1, 1 } } } }
    for _, class in ipairs(CLASSES) do
        local ns = load({ class = class })
        local face = ns.XPBar.NewFace(CreateFrame("Frame", nil, UIParent))
        for i, o in ipairs(cases[class] or { { color = "class" } }) do
            local st = settings(ns, o)
            for _, more in ipairs({ {}, { q = 1400, r = 3000 } }) do
                for e = 0, 10000, 700 do
                    local low = draw(ns, face, st, { e = e, q = more.q, r = more.r })
                    T.truthy(low >= FLOOR, ("%s %d at %d: %.2f"):format(class, i, e, low))
                    if not more.q and class ~= "SHAMAN" and class ~= "WARLOCK" then
                        T.truthy(low >= 4.5, ("%s %d alone at %d: %.2f"):format(class, i, e, low))
                    end
                end
            end
        end
    end
end)

T.test("xp text drawn: the old cream on the owner's yellow is what this measures against", function()
    local ns = load()
    local face = ns.XPBar.NewFace(CreateFrame("Frame", nil, UIParent))
    local o = { color = "class" }
    for _, t in ipairs(ns.XPBar.TEXTS) do o[t[1] .. ".source"] = "custom" end
    T.truthy(draw(ns, face, settings(ns, o), { e = 6000 }) < 1.5, "lost on the fill")
    T.falsy(ns.Render.TextSplitOn(face.center), "a text in one color is whole")
    T.deq({ face.center:GetTextColor() }, { ns.Style.PANEL.text[1], ns.Style.PANEL.text[2], ns.Style.PANEL.text[3], 1 }, "in it")
end)

T.test("xp text drawn: the cut lies on the fill's edge, dark before it and light after", function()
    local ns = load()
    local face = ns.XPBar.NewFace(CreateFrame("Frame", nil, UIParent))
    local st = settings(ns, { color = "class" })
    draw(ns, face, st, { e = 5000 })
    local z = shown(ns, face.center, face)
    T.eq(#z, 2, "two zones")
    T.near(z[1].x1, 220, 1e-6, "cut at half of 440 px")
    T.near(z[2].x0, 220, 1e-6, "with no gap")
    local dark = ns.Style.DarkInk(ns.Style.M028.classes.ROGUE[2])
    for i = 1, 3 do T.near((select(i, z[1].text:GetTextColor())), dark[i], 1e-2, "the Player's ink over the fill") end
    T.truthy(ns.Style.Contrast({ z[2].text:GetTextColor() }, st.trackColor) > 9, "light on the track")
    draw(ns, face, st, { e = 9000 })
    T.falsy(ns.Render.TextSplitOn(face.center), "whole again well inside the fill")
    draw(ns, face, st, { e = 5000, q = 100 })
    T.eq(#shown(ns, face.center, face), 3, "a narrow finished-quest part has its own ink")
end)

-- == The live bar ==

local function step(dt)
    stub.Advance(dt)
    for _, d in ipairs(H.OnUpdateFrames()) do
        if d.frame.__scripts.OnUpdate == d.fn then d.fn(d.frame, dt) end
    end
end

T.test("xp text live: the cut follows the fill in every frame of a glide", function()
    local o = { xp = 440, set = { color = "class" } }
    local ns, b = load(o)
    o.xp = 560
    b.frame:GetScript("OnEvent")(b.frame, "PLAYER_XP_UPDATE")
    local cut, places = 0, {}
    for _ = 1, 100 do
        step(1 / 60)
        T.truthy(worst(ns, b, "percent") >= 4.5, "reads at " .. b.motion.shown.e)
        if ns.Render.TextSplitOn(b.center) then
            local z = shown(ns, b.center, b)
            T.near(z[1].x1, math.floor(b.w * b.motion.shown.e / 1000 + 0.5), 1e-3, "on the edge")
            cut, places[z[1].x1] = cut + 1, true
        end
    end
    local n = 0
    for _ in pairs(places) do n = n + 1 end
    T.truthy(cut > 5 and n > 5, "the edge crossed the text")
    T.falsy(ns.Render.TextSplitOn(b.center), "and passed it")
    T.isnil(b.frame:GetScript("OnUpdate"), "at rest nothing runs")
end)

T.test("xp text live: a reputation's name and percent read, and the turn to a faction draws them", function()
    local ns, b = load()
    b.fx:Show({ value = 3000, max = 6000, rested = 0, banked = 0, known = false, rep = true, color = { 0, 0.6, 0.1 }, reaction = 5,
        label = "Stormwind", level = 30 })
    local face = b.fx.repFace
    T.eq(face.left:GetText(), "Stormwind")
    T.truthy(worst(ns, face, "level") >= FLOOR and worst(ns, face, "percent") >= FLOOR)
    T.truthy(ns.Render.TextSplitOn(face.center), "cut at the fill's end")
    for _, z in ipairs(ns.Render.TextSplitState(face.center).zones) do
        T.truthy(z.frame:GetFrameLevel() < b.fx.top:GetFrameLevel(), "under the light")
    end
    for _, t in ipairs({ b.left, b.center }) do
        for _, z in ipairs(ns.Render.TextSplitState(t).zones or {}) do
            T.truthy(z.frame:GetFrameLevel() < b.fx.under:GetFrameLevel(), "the bar's own under its flash")
        end
    end
end)

T.test("xp text settings: solid, gradient, darkness and opacity, each put back by its reset", function()
    local ns, b = load({ xp = 500, set = { color = "class" } })
    local X, R = ns.XPBar, ns.Render
    local function ink(fs) return { fs:GetTextColor() } end
    T.truthy(R.TextSplitOn(b.center), "Class (dark) to start with")
    X.Set("percent.custom", { 1, 0, 0 })
    X.Set("percent.source", "custom")
    T.deq(ink(b.center), { 1, 0, 0, 1 }, "one color")
    T.falsy(R.TextSplitOn(b.center), "whole")
    X.Set("percent.source", "class")
    T.truthy(R.TextGradientState(b.center).on, "a gradient")
    local pair = ns.Style.M028.classes.ROGUE
    T.near(ink(b.center)[2], pair[2][2], 1e-2, "to the fill's end")
    X.Set("percent.to", { 0, 0, 1 })
    T.deq(ink(b.center), { 0, 0, 1, 1 }, "or a color picked")
    X.Set("percent.source", "classdark")
    T.falsy(R.TextGradientState(b.center).on, "no gradient left")
    X.Set("percent.dark", 0.5)
    X.Set("percent.alpha", 0.6)
    local z = R.TextSplitState(b.center).zones
    T.near(ink(z[1].text)[1], pair[2][1] * 0.5, 1e-2, "the darkness set, exactly")
    T.near(ink(z[1].text)[4], 0.6, 1e-6)
    T.near(ink(z[2].text)[4], 0.6, 1e-6, "the copy's opacity too")
    X.Set("percent.dark", nil)
    T.near(ink(z[1].text)[1], pair[2][1] * (1 - X.DEFAULTS["percent.dark"]), 1e-2, "reset")
    X.Set("labels", false)
    T.falsy(z[1].text:IsShown() or z[2].text:IsShown(), "both go with the texts")
end)

T.test("xp text page: each text has its color, darkness and opacity, live only while they apply", function()
    local ns, b = load({ xp = 500 })
    ns.Workspace.Open("xp")
    ns.Workspace.SelectTab(3)
    local found = {}
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do if type(c) == "table" then found[c.label and T.label(c) or ""] = c end end
    end
    local function off(label) return found[label].o.disabled() == true end
    for i, label in ipairs({ "Level", "Percent", "Right" }) do
        local key = ns.XPBar.TEXTS[i][1]
        T.eq(found[label .. " text color"].o.get(), "classdark", label)
        T.eq(found[label .. " darkness"].o.get(), ns.XPBar.DEFAULTS[key .. ".dark"] * 100)
        T.truthy(off(label .. " solid color") and off(label .. " gradient start") and off(label .. " gradient end"))
        ns.Controls.Set(found[label .. " text color"], "custom")
        T.eq(ns.XPBar.Settings()[key .. ".source"], "custom")
        T.truthy(off(label .. " darkness") and not off(label .. " solid color"))
        ns.Controls.Set(found[label .. " text opacity"], 50)
        T.eq(ns.XPBar.Settings()[key .. ".alpha"], 0.5)
    end
    T.near(select(4, b.center:GetTextColor()), 0.5, 1e-6, "on the live bar")
    ns.Workspace.Close()
end)
