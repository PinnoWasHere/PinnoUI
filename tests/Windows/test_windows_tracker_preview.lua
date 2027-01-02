local stub = require("stub")
local R = require("reach")
local Q = require("quests_world")
local clip = require("chat_clip")
local drawn = require("drawn")

-- The Quest tracker section's sample (docs/tasks/windows-tracker-preview.yaml).

local function open(ns)
    ns.Workspace.Open("windows")
    ns.Workspace.SelectTab(2)
    for _ = 1, 8 do stub.RunTimers() end
    return ns.WindowPreview.Sample("tracker").root, ns.Workspace.Window().world
end

-- Runs fn with every rect solved from its anchors, and each status bar's fill reading far past its frame, as the
-- client gives it before it has drawn the bar at a new size (docs/tasks/bug-preview-tiny-fix.yaml).
local function misread(fn)
    local W, keep = stub.Widget, {}
    for i, key in ipairs({ "GetLeft", "GetRight", "GetTop", "GetBottom" }) do
        keep[key] = W[key]
        W[key] = function(self)
            local p = self.GetParent and self:GetParent()
            local fill = p and p:GetObjectType() == "StatusBar" and p:GetStatusBarTexture() == self
            local v = select(i, clip.Screen(fill and p or self))
            if not v then return nil end
            if fill and i <= 2 then v = v - 9000 end
            return v / self:GetEffectiveScale()
        end
    end
    local ok, err = pcall(fn)
    for key, f in pairs(keep) do W[key] = f end
    if not ok then error(err, 0) end
end

T.test("tracker preview: the sample keeps its size and place when the client misreads a status bar's fill", function()
    local _, ns = Q.load()
    misread(function()
        local root, world = open(ns)
        T.truthy(root:IsVisible())
        T.truthy(world.f > 0.5, "the sample's scale: " .. world.f)
        local wl, wr = ns.Geometry.ScreenRect(world.frame)
        local l, r = ns.Geometry.ScreenRect(root)
        T.truthy(l >= wl and r <= wr, "inside the preview's box")
        -- The flat shadow to the right counts, so the panel stands half its width to the left.
        T.truthy(math.abs((l - wl) - (wr - r)) <= ns.Style.COMIC.drop.x + 2, ("centered, %.1f left and %.1f right"):format(l - wl, wr - r))
        ns.Workspace.Close()
    end)
    R.noErrors()
end)

local function control(ns, label)
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do if c and c.o.label == label then return c end end
    end
end

local function word(ns, text)
    for _, w in ipairs(ns.WindowPreview.Sample("tracker").words) do if w.fs:GetText() == text then return w.fs end end
end

local function sizeOf(ns, text) return select(2, word(ns, text):GetFont()) end

T.test("tracker text: the font and each size are Daylight UI's own settings, and the sample draws them", function()
    local DUI, ns = Q.load()
    open(ns)
    for label, at in pairs({ ["Section header text size"] = { "header", "Quests", 12 },
        ["Quest title text size"] = { "title", "The Defias Brotherhood", 12 },
        ["Objective text size"] = { "objective", "Defias driven back", 11 }, ["Zone name text size"] = { "zone", "Westfall", 10 } }) do
        local c = control(ns, label)
        T.truthy(c, label .. " is on the page")
        local before = sizeOf(ns, at[2])
        c.o.set(18)
        stub.RunTimers()
        T.eq(DUI:Get("Quests", "sizes." .. at[1]), 18, label .. ": saved as Daylight UI's")
        T.truthy(sizeOf(ns, at[2]) > before, label .. ": the sample's grows")
        c.o.reset.run()
        stub.RunTimers()
        T.eq(DUI:Get("Quests", "sizes." .. at[1]), at[3], label .. ": reset")
        T.near(sizeOf(ns, at[2]), before, before * 0.08)      -- the fit is a hair off after a longer sample, which can round a letter by 1 px
    end

    -- Changed in Daylight UI's own options while the page is open.

    local before = sizeOf(ns, "Quests")
    DUI:Set("Quests", "sizes.header", 16)
    stub.RunTimers()
    T.truthy(sizeOf(ns, "Quests") > before, "the open page follows Daylight UI's options")

    local font = control(ns, "Quest tracker font")
    T.truthy(font, "the font is on the page")
    local file, other = ns.Media.FontFile(ns.Media.GENERAL), nil
    for _, c in ipairs(font.o.choices()) do
        if not other and c[1] ~= "general" and ns.Media.FontFile(c[1]) ~= file then other = c[1] end
    end

    -- The fake game answers no file for a text on a font family, so the file asked for is noted.

    local drawn, draw = {}, ns.Render.Font
    ns.Render.Font = function(fs, key, ...)
        drawn[fs] = ns.Media.FontFile(key)
        return draw(fs, key, ...)
    end
    T.truthy(other, "fixture: another font to pick")
    font.o.set(other)
    stub.RunTimers()
    T.eq(DUI:Get("Quests", "media.font"), other)
    for _, w in ipairs(ns.WindowPreview.Sample("tracker").words) do
        T.eq(drawn[w.fs], ns.Media.FontFile(w.face or other), "the sample draws the font picked, the heading its own: " .. w.fs:GetText())
    end
    R.noErrors()
end)

-- Runs fn on the open page with the tracker on screen, its card open on a quest. Answers in screen px at the preview's own fit.
local function beside(opts, fn)
    local DUI, ns, qns = Q.load({ saved = opts.saved })
    for _, s in ipairs(opts.set or {}) do DUI:Set(unpack(s)) end
    if opts.scale then ns.Daylight.Mover.SetDaylightPieceScale(qns.Tracker.MOVER, opts.scale) end
    for key, v in pairs(opts.own or {}) do Q.set(ns, key, v) end
    Q.settle()
    open(ns)
    qns.Clicks.Do("details", Q.trackerRow(qns.Tracker, 3).block.quest)
    Q.settle()
    local world = ns.Workspace.Window().world
    local function live(fs) return select(2, fs:GetFont()) / ns.Geometry.Px(fs:GetParent(), 1) end
    local function sample(kind)
        for _, w in ipairs(ns.WindowPreview.Sample("tracker").words) do if w.px == kind then return live(w.fs) / world.f end end
    end
    fn(DUI, ns, qns, live, sample)
    R.noErrors()
end

local function cardText(card, text)
    for _, fs in ipairs(card.texts) do if (fs:GetText() or ""):find(text, 1, true) then return fs end end
end

T.test("tracker preview: every text is the live one's size at any tracker scale, General scale and text scale", function()
    for _, o in ipairs({ {}, { scale = 1.5 }, { set = { { "general", "fontScale", 1.25 } } }, { scale = 0.8, set = { { "general", "scale", 1.2 } } },
        { set = { { "Quests", "sizes.header", 16 } } } }) do
        o.own = { enabled = true }                      -- the heading's size is PenUltimate UI's, so its look is on
        beside(o, function(_, ns, qns, live, sample)
            local row, header = Q.trackerRow(qns.Tracker, 3), Q.header(qns.Tracker)
            local card = qns.Details.card
            for what, p in pairs({
                title = { row.lines.title.label, "title" },
                header = { header.label, "header" },
                objective = { row.lines["obj:1"].label, "objective" },
                ["card title"] = { card.texts[1], "cardTitle" },
                ["card heading"] = { cardText(card, "Objectives"), "cardHead" },
                ["card text"] = { cardText(card, "Okra"), "cardText" },
            }) do
                T.near(sample(p[2]), live(p[1]), 0.51 / ns.Workspace.Window().world.f, ("%s at scale %s"):format(what, tostring(o.scale)))
            end
        end)
    end
end)

-- beside, where the client's measures of the live heading are read too.
local function measured(set, fn)
    local was = stub.measure
    stub.measure = stub.PixelMeasure()
    local ok, why = pcall(drawn.measured, function()
        beside({ own = { enabled = true }, set = set }, function(DUI, ns, qns)
            local hf = Q.header(qns.Tracker)
            local wide = hf.label:GetStringWidth()
            hf.label.GetWidth = function() return wide end  -- the fake game gives a text with no width set none
            ns.Windows.Kit.Tracker.Header(hf, ns.Windows.Body(qns.Tracker.holder))
            fn(DUI, ns, qns)
        end)
    end)
    stub.measure = was
    if not ok then error(why, 0) end
end

T.test("tracker: the heading's words stand on its block over Daylight UI's own, at any size", function()
    for _, size in ipairs({ 9, 12, 24 }) do
        measured({ { "Quests", "sizes.header", size } }, function(_, ns, qns)
            local label, words = Q.header(qns.Tracker).label, ns.Windows.Body(qns.Tracker.holder).words
            T.eq(words:GetText(), label:GetText(), "the same words")
            T.eq(label:GetAlpha(), 0, "and Daylight UI's are unseen under them")
            T.truthy(select(5, words:GetPoint(1)) > 0, "higher, at size " .. size)
        end)
    end
end)

-- The client keeps one opacity per text: the later of SetAlpha's and SetTextColor's (stub.AlphaRule).
T.test("tracker: the heading is seen once, whatever opacity or color Daylight UI gives its own", function()
    stub.AlphaRule = true
    local ok, why = pcall(measured, {}, function(_, ns, qns)
        local label, b = Q.header(qns.Tracker).label, ns.Windows.Body(qns.Tracker.holder)
        local function once(what)
            T.eq(label:GetAlpha(), 0, what .. ": Daylight UI's own is unseen")
            T.eq(b.words:GetAlpha(), 1, what .. ": the block's words show")
        end
        once("painted")
        label:SetAlpha(1)
        once("as the list's buttons show or go")
        label:SetTextColor(1, 1, 1, 1)
        once("colored again")
        stub.RunTimers()
        once("a frame later")
        label:SetAlpha(0.4)
        T.eq(label:GetAlpha(), 0, "fading: its own is unseen")
        T.eq(b.words:GetAlpha(), 0.4, "and the block's words fade in its place")
        label:SetAlpha(1)
        ns.Daylight.SetOwn("windows.trackerQuestsAlpha", 0)
        Q.settle()
        T.eq(label:GetAlpha(), 1, "no block: its own shows")
        T.eq(b.words:GetAlpha(), 0, "and the block's words do not")
    end)
    stub.AlphaRule = nil
    if not ok then error(why, 0) end
end)

T.test("tracker: with its badge off the live heading is Daylight UI's own text again", function()
    measured({}, function(_, ns, qns)
        local label, b = Q.header(qns.Tracker).label, ns.Windows.Body(qns.Tracker.holder)
        ns.Daylight.SetOwn("windows.trackerQuestsAlpha", 0)
        Q.settle()
        T.eq(label:GetAlpha(), 1, "it shows")
        T.eq(b.words:GetAlpha(), 0, "the block's words do not")
    end)
end)

T.test("tracker preview: the open page follows the tracker's scale from unlock mode", function()
    beside({}, function(_, ns, qns, _, sample)
        local was = sample("title")
        ns.Daylight.Mover.SetDaylightPieceScale(qns.Tracker.MOVER, 1.5)
        stub.RunTimers()
        T.near(sample("title"), was * 1.5, 1.5)
    end)
end)

T.test("tracker preview: titles have the level, capitals and difficulty color Daylight UI gives the live ones", function()
    local was = UnitLevel
    UnitLevel = function() return 20 end
    local INK
    beside({ set = { { "Quests", "capsTitles", true }, { "Quests", "questLevels", true } } }, function(_, ns)
        INK = ns.Style.TRACKER
        T.rgb({ word(ns, "[23] THE DEFIAS BROTHERHOOD"):GetTextColor() }, INK.title, "white while titles do not go by level")
        T.rgb({ word(ns, "Quests"):GetTextColor() }, ns.Style.COMIC.ink, "the heading in dark letters on its badge")
    end)
    beside({ own = { trackerLevels = true }, set = { { "Quests", "capsTitles", true }, { "Quests", "questLevels", true } } }, function(DUI, ns, qns)
        local mine = 20
        for _, w in ipairs({ { "Defias driven back", "objective" }, { "2/3", "count" } }) do
            R.near({ word(ns, w[1]):GetTextColor() }, DUI:Get("Quests", "colors." .. w[2]), w[1] .. " as first drawn")
        end
        T.rgb({ word(ns, "4/40"):GetTextColor() }, INK.quiet, "the count is quiet")
        T.rgb({ word(ns, "Westfall"):GetTextColor() }, ns.Style.COMIC.ink, "the zone's name is dark on its paper tag")
        local fs = word(ns, ("[%d] THE DEFIAS BROTHERHOOD"):format(mine + 3))
        T.truthy(fs, "level and capitals")
        local want = { qns.Look.TitleColor(qns.Tracker.Look(), { diff = DUI.Npc.Data.QuestColor(nil, mine + 3) }) }
        R.near({ fs:GetTextColor() }, want, "its difficulty color")
        DUI:Set("Quests", "capsTitles", false)
        DUI:Set("Quests", "colors.titleMode", "one")
        DUI:Set("Quests", "colors.title", { 0.2, 0.4, 0.6 })
        DUI:Set("Quests", "colors.objective", { 0.6, 0.4, 0.2 })
        stub.RunTimers()
        fs = word(ns, ("[%d] The Defias Brotherhood"):format(mine + 3))
        T.truthy(fs, "changed in Daylight UI's options while the page is open")
        R.near({ fs:GetTextColor() }, { 0.2, 0.4, 0.6 }, "one color")
        R.near({ word(ns, "Defias driven back"):GetTextColor() }, { 0.6, 0.4, 0.2 }, "the objective's color")
        DUI:Set("Quests", "questTags", false)
        stub.RunTimers()
        T.falsy(word(ns, "") and word(ns, ""):IsVisible(), "no tag while tags are off")
    end)
    UnitLevel = was
end)

T.test("tracker preview: the header's tint, its rule and the top line keep clear of the border as the live ones do", function()
    for _, box in ipairs({ false, true }) do
        beside({ set = { { "Quests", "box", box } }, own = { enabled = true, headerAlpha = 1, borderSize = 4 } }, function(_, ns)
            local _, top = ns.Daylight.Windows.Quests.BoxReach()
            for _, p in ipairs(ns.WindowPreview.Sample("tracker").parts) do
                if p.name == "tint" then
                    local px = ns.Geometry.Px(p.frame, 1)
                    local down = -select(5, p.frame:GetPoint(1)) / px - select(5, p.frame:GetRegions():GetPoint(1)) / px
                    T.near(down, math.max(2, p.state.y), 1e-6, "the tint's top, the box " .. tostring(box))
                    T.eq(p.state.y > 0, top > 0, "the header stands where the live one does")
                end
            end
        end)
    end
end)

T.test("tracker zones: a name on its paper tag has room in its row, and Daylight UI's own row is back without the tag", function()
    local _, ns, qns = Q.load()
    local Z, own = ns.Style.TRACKER.zone, { top = 2, gap = 3 }
    local function zone() for _, f in pairs(qns.Tracker.frames) do if f.block and f.block.kind == "zone" then return f end end end
    local function row(what, top, gap)
        Q.settle()
        T.eq(qns.Layout.ZONE_TOP, top, what .. ": the room over the name")
        T.eq(qns.Layout.ZONE_GAP, gap, what .. ": the room under it")
        return zone().block.h
    end
    Q.set(ns, "trackerZoneAlpha", 0)
    Q.set(ns, "enabled", true)
    row("no tag from the start", own.top, own.gap)
    Q.set(ns, "trackerZoneAlpha", 1)
    local tagged = row("tagged", Z.top, Z.gap)
    Q.set(ns, "trackerZoneAlpha", 0)
    local plain = row("no tag", own.top, own.gap)
    T.near(tagged - plain, Z.top + Z.gap - own.top - own.gap, 1e-6, "the row is as much higher")
    Q.set(ns, "trackerZoneAlpha", 1)
    row("tagged again", Z.top, Z.gap)
    Q.set(ns, "enabled", false)
    Q.settle()
    T.eq(qns.Layout.ZONE_TOP, own.top, "windows off")
    T.eq(qns.Layout.ZONE_GAP, own.gap, "windows off")
    R.noErrors()
end)

T.test("tracker preview: the zone name loses its tag's size and room at 0, and has them again with the tag", function()
    local _, ns = Q.load()
    open(ns)
    local function put(alpha)
        ns.Daylight.SetOwn("windows.trackerZoneAlpha", alpha)
        ns.Workspace.Refresh()
        stub.RunTimers()
        local fs = word(ns, "Westfall")
        return { sizeOf(ns, "Westfall"), select(5, fs:GetPoint(1)), (select(2, ns.WindowPreview.TrackerSize())), (fs:GetTextColor()) }
    end
    local tagged, plain, again = put(1), put(0), put(1)
    T.truthy(plain[1] < tagged[1], "Daylight UI's own size")
    T.truthy(plain[2] > tagged[2], "higher in its row")
    T.truthy(plain[3] < tagged[3], "a lower sample")
    T.near(plain[4], ns.Style.TRACKER.quiet[1], 1e-6, "in quiet words")
    T.near(tagged[4], ns.Style.COMIC.ink[1], 1e-6, "dark on the tag")
    for i, v in ipairs(tagged) do T.near(again[i], v, math.abs(v) * 0.005, "as before " .. i) end      -- the fit is a hair off
    R.noErrors()
end)

T.test("tracker preview: no quest is drawn as under the pointer, and the ready one is green, under its own heading or folded as set", function()
    local DUI, ns = Q.load()
    open(ns)
    local S = ns.WindowPreview.Sample("tracker")
    for _, p in ipairs(S.parts) do T.falsy(p.state and p.state.hot, "a hovered row") end
    local function seen(text) local fs = word(ns, text) return fs ~= nil and fs:IsVisible() end
    local title, heading, line = "The Killing Fields", "Ready to turn in", "Return to Farmer Saldean"
    DUI:Set("Quests", "capsTitles", false)
    DUI:Set("Quests", "questLevels", false)
    stub.RunTimers()
    T.rgb({ word(ns, title):GetTextColor() }, ns.Style.TRACKER.ready, "green")
    T.falsy(seen(heading), "among its zone's quests")
    T.truthy(seen(line), "with where to hand it in")
    local tall = S.root:GetHeight()
    DUI:Set("Quests", "readyLast", true)
    DUI:Set("Quests", "foldReady", true)
    for _ = 1, 3 do stub.RunTimers() end
    T.truthy(seen(heading), "under a heading of its own")
    T.falsy(seen(line), "folded")
    T.truthy(S.root:GetHeight() ~= tall, "the sample is as tall as its list")
    R.noErrors()
end)

T.test("tracker preview: the title bar's strip runs behind the heading in the corner while the colors have one", function()
    local _, ns = Q.load()
    open(ns)
    ns.Links.SetGlobal("bar.source", "custom")
    ns.Palette.Changed()
    for _ = 1, 3 do stub.RunTimers() end
    T.truthy(ns.Style.TitleBar, "fixture: the colors have a title bar")
    local shell = ns.WindowPreview.Sample("tracker").parts[1].frame
    local function strip()
        for _, r in ipairs({ shell:GetRegions() }) do if r.titleDots then return r end end
    end
    if ns.Style.TRACKER.corner then
        T.truthy(strip() and strip():IsShown(), "it shows")
        ns.Palette.Choose("dark")
        for _ = 1, 3 do stub.RunTimers() end
        T.eq(strip():IsShown(), false, "and goes with the title bar")
    else
        T.eq(strip(), nil, "retail's headings have none")
    end
    R.noErrors()
end)

T.test("tracker: the live list's title bar is as strong as its badge", function()
    measured({}, function(_, ns, qns)
        ns.Links.SetGlobal("bar.source", "custom")
        ns.Palette.Changed()
        Q.settle()
        local strip = ns.Windows.Body(qns.Tracker.holder).titleStrip
        local function set(v)
            ns.Daylight.SetOwn("windows.trackerQuestsAlpha", v)
            Q.settle()
        end
        set(1)
        local whole = select(4, strip:GetVertexColor())
        T.truthy(strip:IsShown() and whole > 0, "fixture: a title bar")
        set(0.5)
        T.near(select(4, strip:GetVertexColor()), whole / 2, 1e-6)
        set(0)
        T.falsy(strip:IsShown())
    end)
end)
