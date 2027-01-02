local stub = require("stub")
local H = require("pu_harness")
local W = require("banner_world")

-- PenUltimate UI's look on Daylight UI's text banners (PenUltimateUI/Popups/Banners.lua; docs/tasks/text-banners.yaml), on Daylight UI's own code in a fake game.

local function noErrors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

local function ink(fs) return { fs:GetTextColor() } end

-- Banner id's frame as it is drawn: every region of Daylight UI's, what holds it, its place, its paint, its words and its font. PenUltimate UI's own
-- pieces are left out by being hidden.
local function drawn(root)
    local out = {}
    local function region(r, path)
        local at = {}
        for i = 1, r:GetNumPoints() do
            local p, rel, to, x, y = r:GetPoint(i)
            at[i] = ("%s %s %s %.3f %.3f"):format(p, tostring(rel), tostring(to), x or 0, y or 0)
        end
        local words = ""
        if r:GetObjectType() == "FontString" then
            local file, size, flags = r:GetFont()
            words = ("%s | %s %s %s %s | %s | %.3f %.3f %.3f | %s"):format(tostring(r:GetText()), file, size, flags, tostring(r:GetFontObject()),
                r:GetJustifyH(), r:GetTextColor(), select(2, r:GetTextColor()), select(3, r:GetTextColor()), table.concat({ r:GetShadowOffset() }, " "))
        else
            words = table.concat({ r:GetVertexColor() }, " ", 1, 3)
        end
        out[#out + 1] = ("%s %s a%.3f %.2f x %.2f [%s] %s"):format(path, r:GetObjectType(), r:GetAlpha(), r:GetWidth() or 0, r:GetHeight() or 0,
            table.concat(at, "; "), words)
    end
    local function walk(f, path)
        local mine = {}
        for _, r in ipairs({ f:GetRegions() }) do if r:IsShown() then mine[#mine + 1] = r end end
        for i, r in ipairs(mine) do region(r, path .. i) end
        for i, c in ipairs({ f:GetChildren() }) do
            if c.__type ~= "AnimationGroup" and c.__type ~= "Animation" and c:IsShown() and #{ c:GetRegions() } + #{ c:GetChildren() } > 0 then
                walk(c, path .. "c" .. i .. "/")
            end
        end
    end
    walk(root, "")
    table.sort(out)
    return table.concat(out, "\n")
end

-- The Text banners page at a section, and its control of that label.
local function section(w, name)
    w.ns.Workspace.Open("banners")
    for _, b in ipairs(T.sections(w.ns.Workspace.Window())) do if b.text:GetText() == name then b:GetScript("OnClick")() end end
    stub.RunTimers()
end
local function control(w, label)
    for _, row in ipairs(w.ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do if c and c.o.label == label then return c.o end end
    end
    error("no control " .. label)
end

local FRAME = { level = "DaylightUILevelUp", zone = "DaylightUIZoneTitle", quest = "DaylightUIQuestProgress", pull = "DaylightUIPullTimer",
    rep = "DaylightUIRepBanner", death = "DaylightUILastLightTitle", flight = "DaylightUIFlightWelcome" }

T.test("banners: on by default, each on PenUltimate UI's cards with Daylight UI's line out of sight", function()
    local S
    for _, id in ipairs(W.IDS) do
        local w = W.load()
        S = w.ns.Style
        w:show(id)
        local p = w:part(id)
        T.eq(w.ns.Banners.State(id), "on", id)
        local count = 0
        for key, s in pairs(p.shapes) do
            count = count + 1
            if s.pow then T.eq(s.pow.on == true, id == "level", id .. ": " .. key .. ": only a level up has its burst with the words") end
            T.truthy(s.frame:IsShown() and s.frame:GetAlpha() == 1, id .. ": " .. key .. " shows whole")
            T.truthy(s.frame:GetFrameLevel() < p.frame:GetFrameLevel(), id .. ": " .. key .. " lies under the words")
            if s.card then
                local fs, u = p.texts[s.layer.of], w.ns.Geometry.Px(p.frame, 1)
                T.truthy(s.W * u >= fs:GetStringWidth(), id .. ": " .. key .. " holds its words")
                T.eq(s.card.white.on == true, s.kind == "card", id .. ": " .. key .. ": a white line on a card alone")
            end
        end
        T.truthy(count > 0, id .. " has a card")
        for _, r in ipairs(p.veil) do T.falsy(r:GetParent():GetAlpha() > 0, id .. ": Daylight UI's own line is out of sight") end
        for _, r in ipairs(p.glow) do T.falsy(r:GetParent():GetAlpha() > 0, id .. ": no glow or flash") end
        noErrors()
    end
    local w = W.load()
    w:show("level")
    local p = w:part("level")
    T.rgb(ink(p.texts.Number), S.COMIC.ink, "the number, on paper")
    local pow = p.shapes.Burst.pow
    T.eq(pow.fs:GetText(), "Level Up!")
    T.rgb(ink(pow.fs), S.Hex("ffc21f"), "in gold letters")
    T.rgb({ pow.art[2]:GetVertexColor() }, S.MaterialPair("class", "PALADIN")[2], "on a burst in the class's color")
    T.falsy(p.lead:GetParent():GetAlpha() > 0, "Daylight UI's own word is out of sight")
    T.eq(p.texts.Gains:GetText(), "|cffFFF4DF+18|r Health    |cffFFF4DF+2|r Strength    |cffFFF4DF+1|r Stamina")
end)

T.test("banners: off gives Daylight UI's banner back as it drew it, on the screen and in a fight", function()
    for _, id in ipairs(W.IDS) do
        for _, key in ipairs({ "enabled", id .. "On" }) do
            local w = W.load()

            -- As Daylight UI draws it with PenUltimate UI's look never on.

            w:set(key, false)
            w:show(id)
            local plain = drawn(FRAME[id] and _G[FRAME[id]] or stub.skins.CcAlert.frame)
            stub.EnterCombat()
            w:set(key, true)
            T.eq(w.ns.Banners.State(id), "on", id .. ": on at once in a fight")
            T.truthy(drawn(FRAME[id] and _G[FRAME[id]] or stub.skins.CcAlert.frame) ~= plain, id .. ": and it shows")
            w:set(key, false)
            T.truthy(InCombatLockdown(), "the fight lasts")
            T.eq(drawn(FRAME[id] and _G[FRAME[id]] or stub.skins.CcAlert.frame), plain, id .. ": back, by " .. key)
            stub.LeaveCombat()
            stub.RunTimers()
            noErrors()
        end
    end
end)

T.test("banners: a banner dressed as it shows and given back later has Daylight UI's own words and colors", function()
    local w = W.load()
    w:show("zone")
    w:set("zoneOn", false)
    local f = _G.DaylightUIZoneTitle
    T.rgb(ink(f.sub), w.DUI.Style.INK.LABEL, "the subzone")
    T.eq(f.name:GetText(), (w.DUI.Style.AccentText("Hillsbrad Foothills")))
    noErrors()
end)

T.test("banners: a card comes with its words by steps, and a subzone alone has its own card only", function()
    local w = W.load()
    local Z = w.L.ZoneTitle
    Z.Play("Hillsbrad Foothills", "Tarren Mill")
    local p = w:part("zone")
    local c = p.shapes
    T.eq(c.Card.frame:GetAlpha(), 0, "not before it starts")
    local d = w.DUI.Motion.Driver()
    stub.RunOnUpdate(d, 0.02)
    local early = c.Card.frame:GetAlpha()
    T.truthy(early > 0 and early < 1, "on its way")
    T.near(early, p.texts.Place:GetAlpha(), 1e-6, "as far as the name")
    T.near(c.Tag.frame:GetAlpha(), early, 1e-6, "the tag with it")
    w:settle()
    T.eq(c.Card.frame:GetAlpha(), 1)
    T.eq(p.texts.Tagged:GetText(), "Entering")
    Z.Stop()
    w:settle()
    Z.Sub("Tarren Mill")
    w:settle()
    T.truthy(p.frame:IsShown() and c.SubCard.frame:IsShown(), "a subzone alone")
    T.falsy(c.Card.frame:IsShown() or c.Tag.frame:IsShown(), "no empty card over it")
    noErrors()
end)

T.test("banners: a text Daylight UI fades in at once brings its card over a moment", function()
    local w = W.load()
    w:show("zone")
    local s = w:part("zone").shapes.SubCard
    local sub = w:part("zone").texts.Sub
    stub.timeAnimations = true
    sub:SetAlpha(0)
    T.eq(s.frame:GetAlpha(), 0, "a new show starts with none")
    sub:SetAlpha(1)
    T.truthy(s.frame:GetAlpha() < 1, "no jump to whole")
    for _ = 1, 40 do for _, f in ipairs(H.OnUpdateFrames()) do if f.src:find("Passage") then stub.RunOnUpdate(f.frame, 0.05) end end end
    T.eq(s.frame:GetAlpha(), 1)
    noErrors()
end)

T.test("banners: a level up's burst lands as Daylight UI starts it, over the number's tag, and goes with it", function()
    local w = W.load()
    local p = w:part("level")
    local pow = p.shapes.Burst.pow
    T.falsy(pow.front:IsShown(), "nothing before")
    stub.timeTimers = true
    w.L.LevelUp.Play(28, 18, 15, 1, 0, 2, 0, 1, 0)
    T.truthy(pow.front:IsVisible(), "up at once")
    local u, tag = w.ns.Geometry.Px(p.frame, 1), p.shapes.Tag
    local up = select(5, p.shapes.Burst.frame:GetPoint(1))
    T.truthy(up > tag.H * u / 2 and up < tag.H * u / 2 + pow.front:GetHeight() / 2, "its middle over the tag, which lies on its foot")
    w:set("levelWordColor", { 0.1, 0.2, 0.3 })
    T.rgb(ink(pow.fs), { 0.1, 0.2, 0.3 }, "a color picked shows at once")
    T.truthy(pow.front:IsShown(), "and it stays")
    for _ = 1, 90 do
        stub.Advance(0.1)
        stub.RunTimers()
        w:settle()
    end
    T.falsy(pow.front:IsShown() or pow.on, "away with the banner")
    noErrors()
end)

T.test("banners: a quest line fills with its count, green once met, and a finished quest's card is one color", function()
    local w = W.load()
    w:show("quest")
    local S = w.ns.Style
    local function card(i) return w:part("quest", i).shapes.Card.card end
    T.truthy(card(1).part:IsShown() and card(1).dots:IsShown(), "five of eight, dots past it")
    T.rgb({ card(1).part:GetVertexColor() }, S.MaterialPair("class", "PALADIN")[2], "in the class color")
    T.near(w:part("quest", 1).share, 5 / 8, 1e-6)
    T.truthy(card(2).part:IsShown(), "eight of eight")
    T.falsy(card(2).dots:IsShown())
    T.rgb({ card(2).part:GetVertexColor() }, S.GOOD, "met")
    T.rgb(ink(w:part("quest", 2).texts.Words), S.COMIC.ink, "in black")
    T.falsy(card(3).part:IsShown(), "a finished quest")
    T.rgb({ card(3).fill:GetVertexColor() }, S.GOOD)
    T.rgb(ink(w:part("quest", 3).texts.Words), S.COMIC.ink, "in ink on the light card")
    T.eq(w:part("quest", 1).bar.bar:GetAlpha(), 0, "Daylight UI's bar is out of sight")
    noErrors()
end)

T.test("banners: quest lines stand clear of each other", function()
    local w = W.load()
    w:show("quest")
    local u = w.ns.Geometry.Px(w:part("quest", 1).frame, 1)
    for i = 2, 3 do
        local _, _, _, _, y = w:part("quest", i).frame:GetPoint(1)
        T.truthy(-y >= (i - 1) * (w:part("quest", i).shapes.Card.H + 12) * u, "line " .. i)
    end
    w:set("questOn", false)
    T.eq((select(5, w:part("quest", 3).frame:GetPoint(1))), -48, "Daylight UI's own places")
    noErrors()
end)

T.test("banners: a secret quest line is shown whole and never measured", function()
    local w = W.load()
    local row = w.Q.Progress.Show("count", stub.Secret("Mudsnout Gnoll slain: 5/8"), true, 2)
    w:settle()
    T.eq(stub.Plain(row.label:GetText()), "Mudsnout Gnoll slain: 5/8")
    T.eq(row.label:GetNumPoints(), 2, "held inside its card")
    T.rgb({ stub.Plain(row.label:GetTextColor()), stub.Plain(select(2, row.label:GetTextColor())), stub.Plain(select(3, row.label:GetTextColor())) },
        w.ns.Style.Hex("fff4df"))
    w:set("questOn", false)
    w:set("questOn", true)
    T.eq(stub.Plain(row.label:GetText()), "Mudsnout Gnoll slain: 5/8")
    noErrors()
end)

T.test("banners: the pull timer's last seconds, as many as set, and the word at zero", function()
    local w = W.load()
    local S, P = w.ns.Style, w.UF.Pull
    local main, hot = S.Hex("fff4df"), { 0.9, 0.2, 0.4 }
    w:set("pullLastColor", hot)
    P.Start(4.5)
    T.rgb(ink(P.num), main, "5")
    w:set("pullLast", 5)
    T.rgb(ink(P.num), hot, "5, with five picked")
    w:set("pullLast", 3)
    P.Start(2.5)
    T.rgb(ink(P.num), hot, "3")
    stub.Advance(3)
    for _, d in ipairs(H.OnUpdateFrames()) do if d.src:find("Pull%.lua$") then stub.RunOnUpdate(d.frame, 0.1) end end
    T.eq(P.num:GetText(), "Pull")
    T.truthy(w:part("pull").shapes.Go.pow.on, "Go!")
    noErrors()
end)

T.test("banners: at zero Go! lands on its burst in place of the number and its star, and a new count has the number back", function()
    local w = W.load()
    local P = w.UF.Pull
    w.DUI.Motion.On = function() return true end
    stub.timeTimers = true
    P.Start(1.2)
    local p = w:part("pull")
    local go = p.shapes.Go.pow
    local function count(what)
        for _ = 1, 200 do
            if P.num:GetText() == "Pull" then return end
            T.falsy(go.on, what .. ": not before zero")
            stub.Advance(0.01)
            for _, d in ipairs(H.OnUpdateFrames()) do if d.src:find("Pull%.lua$") then stub.RunOnUpdate(d.frame, 0.01) end end
        end
    end
    count("first")
    T.eq(go.fs:GetText(), "Go!")
    T.truthy(go.front:IsVisible())
    T.rgb({ go.art[2]:GetVertexColor() }, { p.shapes.Burst.burst.fill:GetVertexColor() }, "in the star's color")
    T.falsy(p.shapes.Burst.frame:IsShown(), "no star")
    T.falsy(P.num:GetParent():GetAlpha() > 0, "and no word of Daylight UI's")
    w.ns.Banners.Apply()
    T.falsy(p.shapes.Burst.frame:IsShown() or P.num:GetParent():GetAlpha() > 0, "drawn again it is the same")
    P.Start(3)
    T.truthy(p.shapes.Burst.frame:IsShown(), "the star is back")
    T.truthy(P.num:GetParent() == p.middle, "and the number")
    stub.Advance(0.5)
    stub.RunTimers()
    T.falsy(go.front:IsShown(), "Go! is away")
    noErrors()
end)

T.test("banners: an opacity holds while Daylight UI fades the text", function()
    local w = W.load()
    w:show("cc")
    local p = w:part("cc")
    local label, home = p.texts.Name, p.texts.Name:GetParent()
    w:set("ccNameAlpha", 0.4)
    label:SetAlpha(1)
    T.near(label:GetParent():GetAlpha(), 0.4, 1e-6, "through the frame it is in")
    T.eq(label:GetParent():GetParent(), home, "on the alert")
    w:set("ccNameAlpha", 1)
    T.eq(label:GetParent(), home)
    noErrors()
end)

T.test("banners: one size for all, times General's Text size, and a font picked in Daylight UI is used", function()
    local w = W.load()
    w:show("zone")
    local name = w:part("zone").texts.Place
    local function size() return select(2, name:GetFont()) end
    T.near(size(), 38, 0.01)
    w:set("size", 1.5)
    T.near(size(), 57, 0.01, "as set")
    w.DUI:Set("general", "fontScale", 1.25)
    stub.RunTimers()
    T.near(size(), 71.25, 0.01, "times General's Text size")
    local M = w.ns.Media
    T.eq((name:GetFont()), M.FontFile(M.DISPLAY))
    T.eq((w:part("zone").texts.Pvp:GetFont()), M.FontFile("AsapCondensed600"))
    w.DUI:Set("QoL", "zoneTitleFont", "friz")
    T.eq((name:GetFont()), M.FontFile("friz"), "its font once one is picked")
    noErrors()
end)

T.test("banners: a new size is drawn at once on the banner on screen, and on a hidden one as it next shows", function()
    local w = W.load()
    w:show("quest")
    w:show("zone")
    local seen, hidden = w:part("zone"), w:part("quest")
    local function size(fs) return select(2, fs:GetFont()) end
    local _, line = next(hidden.texts)
    local before, tall = size(line), hidden.shapes.Card.H
    hidden.frame:Hide()
    w:set("size", 1.5)
    T.near(size(seen.texts.Place), 57, 0.01, "the one on screen")
    T.near(size(line), before, 0.01, "the hidden one is left for now")
    hidden.frame:Show()
    T.near(size(line), before * 1.5, 0.01, "and has the new size as it shows")
    T.truthy(hidden.shapes.Card.H > tall, "with its card")
    noErrors()
end)

T.test("banners: how long one stays is Daylight UI's", function()
    local w = W.load()
    local L = w.L
    local function times() return table.concat({ L.LevelUp.HOLD, L.RepBanner.HOLD, L.LastLight.T1_OUT, L.LastLight.T2_HOLD, L.Flight.WELCOME_HOLD }, " ") end
    local was = times()
    for key in pairs(w.ns.DEFAULTS.banners) do T.falsy(key:find("Stay"), "no setting " .. key) end
    for _, key in ipairs({ "levelStay", "repStay", "deathStay", "deathBackStay", "flightStay" }) do w.ns.Daylight.SetOwn("banners." .. key, 9) end
    w.ns.Banners.Apply()
    T.eq(times(), was)
end)

T.test("banners: a zone's status color set for the name stays, and a subzone that follows the name keeps it too", function()
    local w = W.load()
    local Z, S = w.L.ZoneTitle, w.ns.Style
    local dark = S.COMIC.ink
    local function play(status)
        Z.Play("Hillsbrad Foothills", "Tarren Mill", nil, Z.COLORS[status])
        w:settle()
        return w:part("zone")
    end
    w.DUI:Set("QoL", "zoneTitlePvP", false)
    w.DUI:Set("QoL", "zoneTitleColor", "zone")
    w.DUI:Set("QoL", "zoneTitleSubColor", "name")
    for _, status in ipairs({ "friendly", "hostile" }) do
        local p = play(status)
        T.rgb(ink(p.texts.Place), Z.COLORS[status], status .. ": the name")
        T.rgb(ink(p.texts.Sub), Z.COLORS[status], status .. ": the subzone, the same as the name")
    end
    T.rgb(ink(play("none").texts.Place), dark, "a zone with no status: PenUltimate UI's")
    w.DUI:Set("QoL", "zoneTitleColor", "accent")
    T.rgb(ink(play("hostile").texts.Place), dark, "the accent: PenUltimate UI's")
    noErrors()
end)

T.test("banners: a color picked on the page for the zone title is Daylight UI's setting, on the banner and the sample", function()
    local w = W.load()
    w:show("zone")
    section(w, "Zone title")
    local blue = { 0.2, 0.4, 0.6 }
    for path, at in pairs({ zoneTitlePvPColor = { "PvP status color", "Custom PvP status color", "Pvp" },
        zoneTitleColor = { "Zone name color", "Custom zone name color", "Place" }, zoneTitleSubColor = { "Subzone color", "Custom subzone color", "Sub" } }) do
        local which, color = control(w, at[1]), control(w, at[2])
        local live, sample = w:part("zone").texts[at[3]], w.ns.WorkspaceBannersPreview.Last("zone")[1].texts[at[3]]
        local first = ink(live)
        T.rgb(ink(sample), first, path .. ": the sample is as the banner")
        T.truthy(color.disabled(), path .. ": no color to pick")
        which.set("custom")
        color.set(blue)
        stub.RunTimers()
        T.rgb(w.DUI:Get("QoL", path .. "Custom"), blue)
        T.rgb(ink(live), blue, path .. ": the banner")
        T.rgb(ink(sample), blue, path .. ": the sample")
        which.set("white")
        stub.RunTimers()
        T.rgb(ink(live), at[3] == "Pvp" and w.DUI.Style.INK.VALUE or first, path .. ": white is PenUltimate UI's, but for the PvP status")
        T.rgb(ink(sample), ink(live))
        which.reset.run()
        stub.RunTimers()
        T.rgb(ink(live), first, path .. ": back")
    end
    noErrors()
end)

T.test("banners: the samples have the zone title's diamond and the standing's color of now", function()
    local w = W.load()
    local BP, WS = w.ns.WorkspaceBannersPreview, w.ns.Workspace
    section(w, "Zone title")
    local gem = BP.Last("zone")[1].glow[2]
    T.truthy(gem and not gem:IsShown(), "none as Daylight UI ships")
    w.DUI:Set("QoL", "zoneTitleGem", true)
    stub.RunTimers()
    T.truthy(gem:IsShown(), "on")
    section(w, "Reputation")
    local pink = { 0.9, 0.3, 0.7 }
    w.L.RepBanner.Color = function() return pink end
    WS.Refresh()
    stub.RunTimers()
    T.rgb({ BP.Last("rep")[1].shapes.Tag.card.fill:GetVertexColor() }, pink, "the sample")
    T.rgb(control(w, "Tag color").get(), pink, "the swatch")
    noErrors()
end)

T.test("banners: a secret line drawn while the look was off keeps its kind", function()
    local w = W.load()
    local S = w.ns.Style
    w:set("questOn", false)
    local row = w.Q.Progress.Show("done", stub.Secret("Mudsnout Gnoll slain: 8/8"), true, 2)
    w:settle()
    w:set("questOn", true)
    local p = w:part("quest")
    T.eq(p.frame, row)
    T.rgb({ p.shapes.Card.card.part:GetVertexColor() }, S.GOOD, "a met objective")
    w:set("questOn", false)
    w.Q.Progress.Clear()
    row = w.Q.Progress.Show("complete", stub.Secret("Elixir of Suffering completed."), true, 3)
    w:settle()
    w:set("questOn", true)
    for i = 1, 3 do if w:part("quest", i).frame == row then p = w:part("quest", i) end end
    T.rgb({ p.shapes.Card.card.fill:GetVertexColor() }, S.GOOD, "a finished quest")
    noErrors()
end)

T.test("banners: a landing's small words stand on the card's corner, and off puts them where Daylight UI had them", function()
    local w = W.load()
    w:show("flight")
    local label, card = w:part("flight").texts.Tagged, w:part("flight").shapes.Card
    T.eq((select(2, label:GetPoint(1))), card.frame)
    w.DUI:Set("QoL", "flightWelcomeSize", 48)
    w:show("flight")
    T.eq((select(2, label:GetPoint(1))), card.frame, "still, after Daylight UI placed them again")
    w:set("flightOn", false)
    T.eq((select(5, label:GetPoint(1))), 58, "where Daylight UI put them last")
    T.eq(label:GetNumPoints(), 1)
    noErrors()
end)

T.test("banners: a return to life is green, a death red", function()
    local w = W.load()
    w:show("death")
    local p, S = w:part("death"), w.ns.Style
    T.rgb({ p.shapes.Card.card.fill:GetVertexColor() }, w.ns.Palette.Of(S.Hex("c9352f")))
    p.texts.Name:SetText(w.DUI.L["Welcome back"])
    T.rgb({ p.shapes.Card.card.fill:GetVertexColor() }, S.GOOD)
    T.rgb(ink(p.texts.Name), S.COMIC.ink, "its words in black")
    T.eq((select(3, p.texts.Name:GetFont())), "", "with no outline to smear them")
    p.texts.Name:SetText("Rest a moment")
    T.rgb(ink(p.texts.Name), S.COMIC.text, "a death's are light again")
    noErrors()
end)

T.test("banners: a banner's size, its mover's scale and General's Scale keep a card's lines as thick as set", function()
    local w = W.load()
    w:show("quest")
    local s = w:part("quest").shapes.Card
    local function snug(what)
        local u = w.ns.Geometry.Px(s.frame, 1)
        T.near(s.frame:GetHeight(), s.H * u, 1e-6, what .. ": as tall as it was laid")
        T.truthy(s.card.key:find(tostring(u), 1, true), what .. ": its lines are laid at this scale")
    end
    snug("at first")
    w.DUI:Set("Quests", "progressScale", 1.6)
    stub.RunTimers()
    snug("Quest pop-up scale")
    w.DUI.Movers.SetPieceScale("quests.progress", 0.7)
    stub.RunTimers()
    snug("the mover's scale")
    w.DUI:Set("general", "scale", 0.8)
    stub.RunTimers()
    snug("General's Scale")
    noErrors()
end)

T.test("banners: a bar texture picked in Daylight UI does not show through on the reputation banner", function()
    local w = W.load()
    w:show("rep")
    local b = _G.DaylightUIRepBanner.bar
    T.falsy(b.grain, "no texture is picked")
    local pick = w.DUI.Style.SharedBar
    w.DUI.Style.SharedBar = function() return "Interface\\Buttons\\WHITE8X8" end
    w.DUI.NotifyStyleChanged()
    stub.RunTimers()
    w.DUI.Style.SharedBar = pick
    T.truthy(b.grain and b.grain:IsShown(), "Daylight UI made it")
    T.falsy(b.grain:IsVisible(), "out of sight, though its blend draws at any opacity")
    w:set("repOn", false)
    T.eq(b.grain:GetParent(), b, "Daylight UI's again")
    T.truthy(b.grain:IsVisible(), "and seen")
    noErrors()
end)

T.test("banners: a name that is secret is not measured", function()
    local w = W.load()
    w:show("zone")
    local p = w:part("zone")
    local asked = 0
    p.texts.Place.GetStringWidth = function() asked = asked + 1 return 100 end
    p.texts.Place:SetText(stub.Secret("Hillsbrad Foothills"))
    w.ns.Banners.Apply()
    T.eq(asked, 0)
    T.near(p.shapes.Card.frame:GetWidth(), p.wide * 0.6, 2, "60% of Daylight UI's line")
    noErrors()
end)

T.test("banners: nothing of PenUltimate UI's runs while no banner shows", function()
    local w = W.load()
    for _, d in ipairs(H.OnUpdateFrames()) do T.falsy(d.src:find("Banner"), "a frame's update: " .. d.src) end
    local calls, dress = 0, w.ns.Render.Font
    w.ns.Render.Font = function(...) calls = calls + 1; return dress(...) end
    for _ = 1, 20 do
        stub.Advance(1)
        stub.RunTimers()
    end
    T.eq(calls, 0, "no text drawn")
    w.ns.Render.Font = dress
end)

T.test("banners: on an API PenUltimate UI is not written on they are left as they are", function()
    local w = W.load()
    w.DUI.API.minor = 31
    w.ns.Banners.Apply()
    w:show("level")
    T.eq(w.ns.Banners.State("level"), "off")
    noErrors()
end)

T.test("banners: the page's switch and a banner's own, clicked", function()
    local w = W.load()
    local WS = w.ns.Workspace
    WS.Open("banners")
    stub.RunTimers()
    local c = WS.Window().switch
    T.truthy(c, "the header's switch")
    T.truthy(c.o.reset.isDefault(), "as shipped, so no reset mark")
    c.o.set(false)
    T.falsy(c.o.reset.isDefault())
    T.eq(w.ns.Banners.State("level"), "off")
    c.o.set(true)
    T.eq(w.ns.Banners.State("level"), "on")
    noErrors()
end)

T.test("banners: only what shows in a fight has an opacity and a size for each piece", function()
    local w = W.load()
    local owned = { cc = true, timeline = true }
    for _, b in ipairs(w.ns.Style.BANNERS.banners) do
        for _, l in ipairs(b[3]) do
            local key = b[1] .. l[1]
            T.eq(w.ns.DEFAULTS.banners[key .. "Alpha"] ~= nil, owned[b[1]] == true and l[4] ~= nil, key .. " opacity")
            T.eq(w.ns.DEFAULTS.banners[key .. "Size"] ~= nil, owned[b[1]] == true and l[5] ~= nil, key .. " size")
        end
    end
    w:show("cc")
    local before = select(2, w:part("cc").texts.Name:GetFont())
    w:set("size", 1.5)
    T.eq(select(2, w:part("cc").texts.Name:GetFont()), before, "the alert keeps its own size")
    noErrors()
end)
