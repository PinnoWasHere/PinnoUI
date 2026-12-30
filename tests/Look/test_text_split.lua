local stub = require("stub")
local Clip = require("chat_clip")

-- Split text at the fill edge (docs/tasks/text-split.yaml): a Class (dark) text draws dark over
-- the health fill and cream everywhere else. The string sits in a clip over the fill's own
-- texture; cream copies sit in clips left and right of the fill and above and below the bar, one
-- on each side the text's box can reach.
-- Class (dark) is a choice: every text here is set to it, since the comic look's are white.
-- The fake game lays nothing out, so each test places the fill texture where the client would for
-- the health it shows, then asks, glyph by glyph, which string draws there and in which color.

local function player(o)
    o = o or {}
    return { name = "Pinno", class = o.class or "ROGUE", isPlayer = true, health = o.health or 3900, maxHealth = 3900,
        pct = o.pct or 100, mana = 100, maxMana = 100, powerType = 3, powerToken = "ENERGY",
        guid = "Player-1-0000TEST", level = 60 }
end

local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player(o) })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    for _, t in ipairs({ "amount", "percent" }) do ns.Player.Set(t .. ".source", "classdark") end
    for k, v in pairs(o.set or {}) do ns.Player.Set(k, v) end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    return DUI, ns
end

local function near3(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for i = 1, 3 do if math.abs(stub.Plain(a[i]) - b[i]) > 1e-6 then return false end end
    return true
end

-- The fill texture where the client puts it for share frac of the bar: from the left, or from
-- the right when the bar fills reversed (the drain flipped).
local function layFill(bar, frac)
    local fill = bar:GetStatusBarTexture()

    -- Two points place it; its own size, secret while health is, is never read.

    fill.GetWidth, fill.GetHeight = function() return 0 end, function() return 0 end
    local l, r = Clip.Screen(bar)
    local w = (r - l) / bar:GetEffectiveScale()
    fill:ClearAllPoints()
    if bar.__reverse then
        fill:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, 0)
        fill:SetPoint("BOTTOMLEFT", bar, "BOTTOMRIGHT", -frac * w, 0)
    else
        fill:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
        fill:SetPoint("BOTTOMRIGHT", bar, "BOTTOMLEFT", frac * w, 0)
    end
end

-- Gives fs and its copies a measured box w by h UI units (the fake game measures no text).
local function measure(ns, fs, w, h)
    local strings = { fs }
    for _, c in pairs(ns.Render.TextSplitState(fs).copies or {}) do strings[#strings + 1] = c end
    for _, s in ipairs(strings) do
        s.GetWidth = function() return w end
        s.GetHeight = function() return h end
    end
    return strings
end

local function inside(x, y, l, r, t, b) return l and x >= l and x < r and y >= b and y < t end

-- For each of n glyphs across fs's box, the strings that draw there, each through its parent's
-- clip: { over = whether the glyph's center is over the fill, inks = { {r, g, b}, ... } }.
local function glyphs(ns, fs, n)
    local strings = measure(ns, fs, 60, 12)
    local l, r, t, b = Clip.Screen(fs)
    local fl, fr, ft, fb = Clip.Screen(fs.__splitBar:GetStatusBarTexture())
    local out = {}
    for i = 1, n do
        local x, y = l + (i - 0.5) * (r - l) / n, (t + b) / 2
        local g = { over = inside(x, y, fl, fr, ft, fb) and true or false, inks = {} }
        for _, s in ipairs(strings) do
            local clip = s:GetParent()
            if s:IsShown() and rawget(clip, "__clips") and inside(x, y, Clip.Screen(clip)) then
                g.inks[#g.inks + 1] = { s:GetTextColor() }
            end
        end
        out[i] = g
    end
    return out
end

-- Each glyph draws once: dark over the fill, cream elsewhere. Returns the dark and cream counts.
local function checkGlyphs(ns, fs, dark, cream, what)
    local nDark, nCream = 0, 0
    for i, g in ipairs(glyphs(ns, fs, 12)) do
        T.eq(#g.inks, 1, ("%s: glyph %d draws once"):format(what, i))
        if g.over then
            T.truthy(near3(g.inks[1], dark), ("%s: glyph %d over the fill is dark"):format(what, i))
            nDark = nDark + 1
        else
            T.truthy(near3(g.inks[1], cream), ("%s: glyph %d past the fill is cream"):format(what, i))
            nCream = nCream + 1
        end
    end
    return nDark, nCream
end

-- The sides split state st draws a copy on, sorted.
local function sides(st)
    local out = {}
    for side in pairs(st.copies) do out[#out + 1] = side end
    table.sort(out)
    return out
end

local function darkOf(S, class) return S.DarkInk(S.M028.classes[class][2], S.TEXT_DARK.darkness) end

-- Puts the fill edge through the middle of fs's box: the share of the bar at that x.
local function straddle(ns, fs, bar)
    measure(ns, fs, 60, 12)
    local l, r = Clip.Screen(fs)
    local bl, br = Clip.Screen(bar)
    local frac = ((l + r) / 2 - bl) / (br - bl)
    return bar.__reverse and 1 - frac or frac
end

T.test("text split: at 89% a Rogue's percent straddling the fill edge draws dark over the fill and cream over the well", function()
    local _, ns = load({ pct = 89, health = 3471 })
    local f, S = ns.Player.Frame(), ns.Style
    local fs = f.text.percent
    fs.__splitBar = f.health
    local st = ns.Render.TextSplitState(fs)
    T.truthy(st.on, "the percent is split")
    T.eq(fs:GetParent(), st.clips.dark, "the string sits in the clip over the fill")
    T.deq(sides(st), { "right" }, "inside the bar's band: one copy, on the well's side")
    T.eq(st.copies.right:GetParent(), st.clips.right, "its copy in its clip")
    T.truthy(rawget(st.clips.right, "__clips"), "the clip clips its children")
    T.truthy(rawget(st.clips.dark, "__clips"), "the dark clip clips")
    T.eq(st.clips.dark.__points[1][1], "ALL", "the dark clip is laid on the fill")
    T.eq(st.clips.dark.__points[1][2], f.health:GetStatusBarTexture(), "the fill's own texture")
    layFill(f.health, 0.89)
    local d, c = checkGlyphs(ns, fs, darkOf(S, "ROGUE"), S.COMIC.white, "89%, as laid out")
    layFill(f.health, straddle(ns, fs, f.health))
    d, c = checkGlyphs(ns, fs, darkOf(S, "ROGUE"), S.COMIC.white, "edge through the text")
    T.truthy(d > 0 and c > 0, ("both halves: %d dark, %d cream"):format(d, c))
    T.eq(#stub.errors, 0)
end)

T.test("text split: at 100% every glyph is dark; at 0% every glyph is cream", function()
    local _, ns = load()
    local f, S = ns.Player.Frame(), ns.Style
    local fs = f.text.percent
    fs.__splitBar = f.health
    layFill(f.health, 1)
    local d, c = checkGlyphs(ns, fs, darkOf(S, "ROGUE"), S.COMIC.white, "100%")
    T.eq(c, 0, "no cream at full")
    T.truthy(d > 0)
    layFill(f.health, 0)
    d = checkGlyphs(ns, fs, darkOf(S, "ROGUE"), S.COMIC.white, "0%")
    T.eq(d, 0, "no dark on an empty bar")
end)

T.test("text split: a text the frame never draws is not split", function()
    local _, ns = load({ set = { showPercent = false } })
    local f = ns.Player.Frame()
    T.falsy(ns.Render.TextSplitState(f.text.percent).on, "a hidden percent stays whole")
    T.truthy(ns.Render.TextSplitState(f.text.amount).on, "the amount splits")
    T.truthy(ns.Player.Set("showPercent", true))
    T.truthy(ns.Render.TextSplitState(f.text.percent).on, "shown again: split")
end)

T.test("text split: the copies take every text, font, shadow, point and visibility the string takes", function()
    local _, ns = load({ pct = 30, health = 1170 })
    local f = ns.Player.Frame()
    local fs = f.text.percent
    local st = ns.Render.TextSplitState(fs)
    measure(ns, fs, 60, 12)
    stub.units.player.pct, stub.units.player.health = 31, 1209
    stub.FireEvent("UNIT_HEALTH", "player")
    for side, copy in pairs(st.copies) do
        T.eq(copy.__plainText, fs.__plainText, side .. ": the same text")
        T.eq(copy:GetFontObject(), fs:GetFontObject(), side .. ": the same font")
        T.deq(copy.__shadowOffset, fs.__shadowOffset, side .. ": the same shadow offset")
        T.deq(copy.__shadowColor, fs.__shadowColor, side .. ": the same shadow color")
        T.eq(copy.__points[1][2], fs, side .. ": hangs on the string")
        T.deq({ Clip.Screen(copy) }, { Clip.Screen(fs) }, side .. ": lies on the string")
        T.eq(copy:GetJustifyH(), fs:GetJustifyH(), side .. ": the same justification")
        T.eq(copy:IsShown(), fs:IsShown(), side .. ": shown with it")
    end
    T.truthy(ns.Player.Set("percent.size", 20))
    T.truthy(ns.Player.Set("percent.x", -30))
    T.truthy(ns.Player.Set("percent.align", "LEFT"))
    st = ns.Render.TextSplitState(fs)
    measure(ns, fs, 60, 12)
    T.eq(st.copies.left.__points[1][1], "TOPLEFT", "a left-justified string hangs its copies by the top left")
    for side, copy in pairs(st.copies) do
        T.eq(copy:GetFontObject(), fs:GetFontObject(), side .. ": a new size")
        T.deq({ Clip.Screen(copy) }, { Clip.Screen(fs) }, side .. ": in the new place")
        T.truthy(near3({ copy:GetTextColor() }, ns.Style.COMIC.white), side .. ": still cream after a font change")
    end
    stub.units.player.pct = stub.Secret(40)
    stub.units.player.health = stub.Secret(1560)
    stub.FireEvent("UNIT_HEALTH", "player")
    for side, copy in pairs(st.copies) do
        T.truthy(type(copy.__text) == "table" and copy.__text.secretFormat, side .. ": a secret text passes whole")
        T.eq(copy.__plainText, fs.__plainText, side .. ": the same secret text")
    end
    T.eq(#stub.errors, 0)
end)

T.test("text split: a text moved off the bar draws cream above, below and beside it", function()
    local _, ns = load()
    local f, S = ns.Player.Frame(), ns.Style
    local fs = f.text.percent
    fs.__splitBar = f.health
    for _, move in ipairs({ { "percent.y", 60 }, { "percent.y", -60 }, { "percent.x", -500 } }) do
        ns.Player.Reset("percent.x")
        ns.Player.Reset("percent.y")
        T.truthy(ns.Player.Set(move[1], move[2]))
        layFill(f.health, 1)
        local d, c = checkGlyphs(ns, fs, darkOf(S, "ROGUE"), S.COMIC.white, move[1] .. " " .. move[2])
        T.eq(d, 0, move[1] .. ": nothing dark off the bar")
        T.truthy(c > 0)
    end
end)

T.test("text split: a text gets a copy only on the sides its box can reach, from its settings", function()
    local _, ns = load()
    local f = ns.Player.Frame()
    local fs = f.text.percent
    local P = ns.Player
    local function drawn(what, want)
        T.deq(sides(ns.Render.TextSplitState(fs)), want, what)
        for side, c in pairs(ns.Render.TextSplitState(fs).made) do
            if not ns.Render.TextSplitState(fs).copies[side] then T.falsy(c:IsShown(), what .. ": " .. side .. " hidden") end
        end
    end
    drawn("on the bar", { "right" })
    T.truthy(P.Set("percent.y", 60))
    drawn("wholly above the bar", { "above" })
    T.truthy(P.Set("percent.y", -60))
    drawn("wholly below", { "below" })
    T.truthy(P.Set("percent.y", 12))
    drawn("across the top edge", { "above", "right" })
    P.Reset("percent.y")
    T.truthy(P.Set("percent.x", -500))
    drawn("past the bar's start", { "left", "right" })
    P.Reset("percent.x")
    drawn("back on the bar", { "right" })
    local copy = ns.Render.TextSplitState(fs).copies.right
    stub.units.player.pct, stub.units.player.health = 55, 2145
    stub.FireEvent("UNIT_HEALTH", "player")
    T.eq(copy.__plainText, fs.__plainText, "the drawn copy takes the new text")
    T.truthy(P.Set("percent.y", 60))
    local above = ns.Render.TextSplitState(fs).copies.above
    T.eq(above.__plainText, fs.__plainText, "a copy drawn later takes the text it missed")
    T.deq(above.__shadowOffset, fs.__shadowOffset, "and the shadow")
    T.deq(above.__shadowColor, fs.__shadowColor, "in its color")
    T.eq(#stub.errors, 0)
end)

T.test("text split: the Target's drain runs the other way and the split follows the fill", function()
    local TW = require("target_world")
    local _, ns = TW.load({ target = TW.mob() })
    local f, S = ns.Player.Target.Frame(), ns.Style
    T.truthy(ns.Player.Target.Set("percent.source", "classdark"))
    T.truthy(f.health.__reverse, "the Target fills from the right")
    local fs = f.text.percent
    fs.__splitBar = f.health
    T.truthy(ns.Render.TextSplitState(fs).on, "split")
    local dark = S.DarkInk(S.COMIC.reactions.HOSTILE[2], S.TEXT_DARK.darkness)
    layFill(f.health, straddle(ns, fs, f.health))
    T.deq(sides(ns.Render.TextSplitState(fs)), { "left" }, "the well's side is the left")
    local d, c = checkGlyphs(ns, fs, dark, S.COMIC.white, "reversed")
    T.truthy(d > 0 and c > 0, ("both halves reversed: %d dark, %d cream"):format(d, c))
    T.eq(#stub.errors, 0)
end)

T.test("text split: Solid and Gradient texts stay whole; a source change puts the string back", function()
    local _, ns = load()
    local f = ns.Player.Frame()
    local fs = f.text.percent
    local home = ns.Render.TextSplitState(fs).home
    T.truthy(home, "split from the start")
    T.falsy(ns.Render.TextSplitState(f.text.name).on, "the Solid name is whole")
    T.truthy(ns.Player.Set("percent.source", "class"))
    local st = ns.Render.TextSplitState(fs)
    T.falsy(st.on, "Gradient: whole")
    T.eq(fs:GetParent(), home, "back on its layer")
    T.truthy(next(st.made), "copies were made")
    for side, copy in pairs(st.made) do T.falsy(copy:IsShown(), side .. ": copy hidden") end
    T.truthy(ns.Render.TextGradientState(fs).on, "the gradient draws")
    T.truthy(ns.Player.Set("percent.source", "classdark"))
    T.truthy(ns.Render.TextSplitState(fs).on, "split again")
    T.falsy(ns.Render.TextGradientState(fs).on, "no gradient under the split")
    T.truthy(ns.Player.Set("architecture", "porcelain"))
    T.falsy(ns.Render.TextSplitState(fs).on, "Porcelain draws it whole")
    T.eq(#stub.errors, 0)
end)

T.test("text split: both sides cast the text's own shadow, black when switched on", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    local c = P.Settings()["percent.shadowColor"]
    T.eq(c[1] + c[2] + c[3], 0, "black by default")
    T.near(P.Settings()["percent.shadowAlpha"], 0.9, 1e-9, "at 90%")
    T.truthy(P.Set("percent.shadow", true))
    T.truthy(P.Set("percent.shadowColor", { 1, 1, 1 }))
    local copy = ns.Render.TextSplitState(f.text.percent).copies.right
    T.eq(copy.__shadowColor[1], 1, "a set shadow reaches the cream copies")
    T.eq(f.text.percent.__shadowColor[1], 1, "and the dark string")
end)

T.test("text split: the target of target, Party and Raid split their Class (dark) texts", function()
    local TT = require("tot_world")
    local _, ns = TT.load({ rail = true, tot = TT.ally() })
    local inst = ns.Player.TargetTarget
    for _, t in ipairs({ "name", "percent" }) do inst.Set(t .. ".source", "classdark") end
    local f = inst.Frame()
    T.truthy(ns.Render.TextSplitState(f.text.percent).on, "ToT percent")
    T.falsy(ns.Render.TextSplitState(f.text.name).on, "the rail draws the ToT's name, so the bar's name is not split")
    T.truthy(inst.Set("rail.on", false))
    T.truthy(ns.Render.TextSplitState(inst.Frame().text.name).on, "ToT name on the bar with the rail off")
    local PW = require("party_world")
    local _, ns2 = PW.Load()
    T.truthy(ns2.Party.Set("percent.source", "classdark"))
    T.truthy(ns2.Render.TextSplitState(ns2.Party.Tile(1).Frame().text.percent).on, "Party percent")
    PW.Clean()
    local RW = require("raid_world")
    local _, ns3 = RW.Load({ raid = 5 })
    for _, t in ipairs({ "name", "percent" }) do T.truthy(ns3.Raid.Set(t .. ".source", "classdark")) end
    local rf = ns3.Raid.Tile(1).Frame()
    for _, name in ipairs({ "name", "percent" }) do
        local st = ns3.Render.TextSplitState(rf.text[name])
        T.truthy(st.on, "Raid " .. name)
        T.eq(st.clips.dark.__points[1][2], rf.health:GetStatusBarTexture(), "Raid " .. name .. ": on the tile's fill")
        T.eq(st.clips.dark:GetFrameLevel(), rf.text.layer:GetFrameLevel(), "Raid " .. name .. ": at the text's level")
    end
    local pst = ns3.Render.TextSplitState(rf.text.percent)
    T.truthy(pst.copies.right and not pst.copies.left, "Raid percent: the well's copy on the right of the left drain")
    T.truthy(ns3.Raid.Set("fillFrom", "right"))
    pst = ns3.Render.TextSplitState(ns3.Raid.Tile(1).Frame().text.percent)
    T.truthy(ns3.Raid.Tile(1).Frame().health:GetReverseFill(), "the drain flipped")
    T.truthy(pst.copies.left and not pst.copies.right, "the drain flipped: the well's copy moves to the left")
    T.truthy(ns3.Raid.Set("name.source", "custom"))
    T.truthy(ns3.Raid.Set("name.color", { 0.2, 0.3, 0.9 }))
    T.falsy(ns3.Render.TextSplitState(ns3.Raid.Tile(1).Frame().text.name).on, "a set name color is Solid and whole")
    RW.Clean()
end)

T.test("text split: a text written before its first split gives its copies its words, font and place", function()
    local _, ns = load()
    local R = ns.Render
    local bar = R.Bar(UIParent, "Flat")
    bar:SetSize(100, 20)
    local fs = R.Text(bar, nil, { 0, 0, 0 })
    fs:SetJustifyH("RIGHT")
    R.Font(fs, nil, 12)
    fs:SetText(stub.Secret("41%"))
    R.TextSplit(fs, bar, { 1, 1, 1 })
    local n = 0
    for side, c in pairs(R.TextSplitState(fs).copies) do
        n = n + 1
        T.eq(stub.Text(c), "41%", side)
        T.eq(c:GetFontObject(), fs:GetFontObject(), side)
        T.eq((c:GetPoint(1)), "TOPRIGHT", side)
    end
    T.truthy(n > 0, "it splits")
    T.eq(table.concat(stub.errors, "\n"), "")
end)
