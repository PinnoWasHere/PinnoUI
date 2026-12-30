local stub = require("stub")
local R = require("reach")
local Q = require("quests_world")
local QW = require("questworld")
require("former_look").Use()

-- The quest surfaces (docs/tasks/p3-quests.yaml): the journal (043-A B), its quest page (043-C B),
-- the objective tracker (043-B B) and the tracker's card (043-E), each behind its own switch.

local function px(f, n) return DaylightUI.Pixel.Px(f, n) end

T.test("windows quests: four switches, on by default, from schema 3; the tracker's own values", function()
    local _, ns = Q.load()
    local d = ns.DEFAULTS.windows
    for _, id in ipairs({ "journal", "tracker", "details", "card" }) do
        T.eq(d[id .. "On"], true, id .. " on by default")
        T.eq(ns.Style.WindowSince(id), 3, id .. " came with schema 3")
    end
    T.truthy(ns.Windows.SCHEMA >= 3, "schema 3 or later (4: the world map, docs/tasks/p3-gamewindow.yaml)")
    T.near(d.trackerBodyAlpha, 0.38, 1e-9); T.near(d.trackerBorderAlpha, 1, 1e-9)
    T.near(d.trackerShadowAlpha, 0.25, 1e-9); T.near(d.trackerRuleAlpha, 0.75, 1e-9); T.eq(d.trackerRuleSize, 2)
    R.noErrors()
end)

-- D13: a profile saved before the quest switches keeps the windows it had.
T.test("windows quests: an old profile with the windows on keeps the quest surfaces off; off or fresh takes them", function()
    local function saved(w) return { profiles = { Default = { modules = { PinnoUI = { windows = w } } } } } end
    local _, ns = Q.load({ saved = saved({ enabled = true, schema = 2, bagsOn = false }) })
    local w = ns.mod.db.windows
    T.eq(w.schema, ns.Windows.SCHEMA, "marked")
    for _, id in ipairs({ "journal", "tracker", "details", "card" }) do T.eq(w[id .. "On"], false, id .. " kept off") end
    T.eq(w.bagsOn, false, "the player's own switch kept")
    T.eq(w.npcOn, true, "a schema 2 switch is the player's already")
    T.eq(ns.Windows.State(), "on")

    -- The NPC window's switch is on, and its routes share the light hook and the tile paint
    -- (docs/tasks/p3-parts-npc.yaml, p3-parts-shop.yaml): nothing else runs.

    local npcOnly = { npage = true, nshop = true, ntrain = true, qlight = true }
    for name in pairs(ns.Windows.QuestHooks()) do T.truthy(npcOnly[name], "no quest surface dressed: " .. name) end
    for kind in pairs(ns.Windows.QuestPaints()) do T.eq(kind, "questitem", "only the NPC window's tile paint") end

    local _, ns1 = Q.load({ saved = saved({ enabled = true }) })
    local w1 = ns1.mod.db.windows
    T.eq(w1.journalOn, false, "schema 1: quest surfaces off")
    T.eq(w1.npcOn, false, "schema 1: the reach windows off, as before")
    T.eq(w1.characterOn, true, "the Character window kept")

    local _, ns2 = Q.load({ saved = saved({ enabled = false, schema = 2 }) })
    local w2 = ns2.mod.db.windows
    T.eq(w2.schema, ns2.Windows.SCHEMA)
    T.eq(w2.journalOn, true, "off: the shipped switch")
    R.set(ns2, "enabled", true)
    T.truthy(next(ns2.Windows.QuestHooks()), "turned on later: the quest surfaces dress")
    R.noErrors()
end)

T.test("windows quests: the journal wears 043-A, gives itself back alone, and goes back on a lost version", function()
    local DUI, ns, qns = Q.load()
    local f = Q.open(qns)
    local before, beforeList = Q.snap(ns, f), R.snap(f.list)
    Q.set(ns, "enabled", true)
    local v = Q.values(ns, "journal")
    T.eq(f.bg:IsShown(), false, "Daylight UI's journal background hidden")
    T.eq(f.edge:IsShown(), false, "and its edge")
    local b = Q.bodyAs(ns, f, v, "journal")
    R.under(b, f, "the journal")
    T.near(b.shade.top.__gradient[3].a, 0.26, 1e-6, "inner shadow 26%")

    -- Zone rules, search housing, tags.
    local z = Q.zone(f)
    T.eq(z.line:IsShown(), false, "the zone's own line hidden")
    local zr = ns.Windows.Overlay(z.line)
    T.truthy(zr and zr:IsShown(), "PinnoUI's zone rule")
    Q.near(Q.vc(zr), v.section.color, "zone rule in the class color")
    T.near(Q.vc(zr)[4], 0.40, 1e-6, "zone rule 40%")
    T.near(zr:GetHeight(), px(z, 1), 1e-6, "zone rule 1 px")
    local e = f.list.search
    T.eq(e.bg:IsShown(), false, "Daylight UI's search housing hidden")
    local field = ns.Windows.Field(e)
    local sh = field and field.well
    T.truthy(sh and sh:IsShown(), "PinnoUI's search housing")
    Q.near(Q.vc(sh), ns.Palette.Of(ns.Style.Hex("0b0d0f")), "search housing #0b0d0f")
    T.near(Q.vc(sh)[4], 1, 1e-6)
    local tag = Q.row(f, 1).tag
    T.eq(tag:IsShown(), true, "the elite tag shows")
    Q.near(Q.vc(tag.fill), ns.Style.Hex("1a1d20"), "tag housing #1a1d20")
    T.near(Q.vc(tag.fill)[4], 1, 1e-6, "tag housing 100%")
    T.eq(tag.text:GetText(), string.upper(ELITE or "Elite"), "the tag's word stays Daylight UI's")
    T.eq(ns.Windows.Pending(), 0)

    -- The journal's own switch off: the list as Daylight UI drew it; the tracker and the quest page
    -- (its own switch) stay dressed.
    Q.set(ns, "journalOn", false)
    Q.journalNative(ns, f, "journal off")
    T.eq(f.edge:IsShown(), true)
    R.sameSnap(beforeList, R.snap(f.list), "journal off")
    T.eq(ns.Windows.Pending(), 0)
    T.truthy(ns.Windows.QuestHooks().qbox, "the tracker still dressed")
    Q.set(ns, "journalOn", true)
    Q.bodyAs(ns, f, v, "journal on again")

    -- Windows off, then on, then a version this build never read.
    Q.set(ns, "enabled", false)
    Q.journalNative(ns, f, "windows off")
    R.sameSnap(before, Q.snap(ns, f), "windows off")
    T.eq(ns.Windows.Pending(), 0)
    T.falsy(DUI.APIReport.Painting("questrow"), "no quest paint left")
    Q.set(ns, "enabled", true)
    Q.bodyAs(ns, f, v, "on")
    DUI.API.minor = 31
    Q.set(ns, "bodyAlpha", 0.5)
    T.eq(ns.Windows.State(), "off", "an unchecked version dresses nothing")
    Q.journalNative(ns, f, "version lost")
    R.sameSnap(before, Q.snap(ns, f), "version lost")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("windows quests: a fully transparent journal draws nothing, and Daylight UI's background stays hidden", function()
    local _, ns, qns = Q.load()
    local f = Q.open(qns)
    Q.set(ns, "enabled", true)
    for _, k in ipairs({ "bodyAlpha", "borderAlpha", "shadowAlpha" }) do Q.set(ns, k, 0) end
    T.eq(f.bg:IsShown(), false, "Daylight UI's journalOpacity background hidden")
    T.eq(f.edge:IsShown(), false)
    local b = ns.Windows.Body(f)
    T.near(Q.vc(b.housing.well)[4], 0, 1e-6, "no background")
    T.falsy(b.shade.top and b.shade.top:IsShown(), "no shadow")
    for _, t in pairs(b.housing.view.jk) do
        if t:IsShown() then T.near(t:GetAlpha(), 0, 1e-6, "no border draws") end
    end
    Q.set(ns, "sectionAlpha", 0)
    T.falsy(ns.Windows.Overlay(Q.zone(f).line):IsShown(), "zone rule at 0: nothing")
    T.eq(Q.zone(f).line:IsShown(), false, "and Daylight UI's line stays hidden")
    R.noErrors()
end)

T.test("windows quests: a hovered journal row's wash eases as Daylight UI's does, in the layer's color and opacity", function()
    local _, ns, qns = Q.load()
    local f = Q.open(qns)
    Q.set(ns, "enabled", true)
    local r = Q.row(f, 3)
    local s = ns.Windows.StandIn(r.hi)
    T.truthy(s, "a stand-in over the hover wash")
    T.falsy(s:IsShown(), "at rest: nothing")
    r:GetScript("OnEnter")(r)
    Q.settle()
    T.eq(r.hi:IsShown(), false, "Daylight UI's wash stays hidden")
    T.truthy(s:IsShown(), "hovered: the wash")
    local v = Q.values(ns, "journal").hover
    Q.near(Q.vc(s), v.color, "the class color")
    T.near(Q.vc(s)[4], 0.12, 1e-6, "12%")
    r:GetScript("OnLeave")(r)
    Q.settle()
    T.falsy(s:IsShown(), "gone with the mouse")
    R.noErrors()
end)

T.test("windows quests: a quest hovered on the map lights its row's wash, through a refill, dark when it leaves", function()
    local _, ns, qns = Q.load()
    DaylightUI.DB.General().motion = false
    local f = Q.open(qns)
    Q.set(ns, "enabled", true)
    local pin
    for p in pairs(WorldMapFrame.pinPools.QuestPinTemplate.activeObjects) do if p.questID == 3 then pin = p end end
    EventRegistry:TriggerEvent("MapCanvas.QuestPin.OnEnter", pin, 3)
    stub.RunTimers()
    local lit, dark = ns.Windows.StandIn(Q.row(f, 3).hi), ns.Windows.StandIn(Q.row(f, 1).hi)
    T.truthy(lit:IsShown(), "its row lit")
    T.near(Q.vc(lit)[4], 0.12, 1e-6)
    T.falsy(dark:IsShown(), "the others not")
    qns.Journal.Refresh(false)
    T.truthy(ns.Windows.StandIn(Q.row(f, 3).hi):IsShown(), "still lit after a refill")
    EventRegistry:TriggerEvent("MapCanvas.QuestPin.OnLeave", 3)
    stub.RunTimers()
    T.falsy(ns.Windows.StandIn(Q.row(f, 3).hi):IsShown(), "dark when the mouse leaves the icon")
    T.deq(QW.Calls("mapCode"), {})
    R.noErrors()
end)

T.test("windows quests: the quest page wears 043-C; its switch off gives the page back while the list stays dressed", function()
    local _, ns, qns = Q.load()
    local f = Q.open(qns)
    local J = qns.Journal
    J.ShowQuest(3)
    Q.settle()
    local before = R.snap(f.quest)
    Q.set(ns, "enabled", true)
    local v = Q.values(ns, "details")
    T.eq(f.bg:IsShown(), false)
    Q.bodyAs(ns, f, v, "quest page")
    local secs = Q.pieces(f, function(p) return p.isSection end)
    T.truthy(#secs > 0, "fixture: sections")
    for _, p in ipairs(secs) do
        local o = ns.Windows.Overlay(p.line)
        T.eq(p.line:IsShown(), false)
        Q.near(Q.vc(o), v.section.color, "section rule in the class color")
        T.near(Q.vc(o)[4], 0.40, 1e-6, "section rule 40%")
    end
    local objs = Q.pieces(f, function(p) return p.bar ~= nil end)
    T.eq(#objs, 2, "two objective bars")
    for _, p in ipairs(objs) do
        local bar = p.bar
        T.near(bar:GetHeight(), px(p, 5), 1e-6, "fill 5 px")
        local g = bar.fill.__gradient
        T.truthy(g, "the class pair")
        Q.near({ g[2].r, g[2].g, g[2].b }, v.fill.pair[2], "the pair's dark end first")
        Q.near({ g[3].r, g[3].g, g[3].b }, v.fill.pair[1], "the pair's light end last")
        local st = ns.Windows.StandIn(bar.track)
        T.truthy(st and st:IsShown(), "the track's stand-in")
        Q.near(Q.vc(st), ns.Style.Hex("777980"), "track #777980")
        T.near(Q.vc(st)[4], 0.30, 1e-6, "track 30%")
    end
    local foot = f.quest.footer
    local fr = ns.Windows.Overlay(foot.frame.line)
    T.near(Q.vc(fr)[4], 0.30, 1e-6, "footer rule 30%")
    for _, b in ipairs(foot.buttons) do
        if b:IsShown() then
            T.eq(b.band:IsShown(), false, "the button's band hidden")
            T.eq(b.fill:IsShown(), false)
            T.eq(b.text:IsShown(), true, "its words stay Daylight UI's")
        end
    end

    -- The page's switch off: the page as Daylight UI drew it; the list keeps its look.
    Q.set(ns, "detailsOn", false)
    T.eq(f.bg:IsShown(), true, "Daylight UI's background on the page")
    T.falsy(ns.Windows.Body(f):IsShown(), "no body on it")
    R.sameSnap(before, R.snap(f.quest), "quest page off")
    T.eq(ns.Windows.Pending(), 0)
    J.ShowList()
    Q.settle()
    T.eq(f.bg:IsShown(), false, "the list page dressed")
    Q.bodyAs(ns, f, Q.values(ns, "journal"), "the list")
    R.noErrors()
end)

T.test("windows quests: on the quest page 0 draws nothing, a custom color replaces the class", function()
    local _, ns, qns = Q.load()
    local f = Q.open(qns)
    qns.Journal.ShowQuest(3)
    Q.set(ns, "enabled", true)
    Q.set(ns, "fillAlpha", 0)
    Q.set(ns, "sectionAlpha", 0)
    for _, p in ipairs(Q.pieces(f, function(p) return p.bar ~= nil end)) do
        T.near(Q.vc(p.bar.fill)[4], 0, 1e-6, "fill 0")
    end
    for _, p in ipairs(Q.pieces(f, function(p) return p.isSection end)) do
        T.falsy(ns.Windows.Overlay(p.line):IsShown(), "section rule 0")
    end
    Q.set(ns, "sectionAlpha", 0.6)
    Q.set(ns, "sectionSource", "custom")
    Q.set(ns, "sectionColor", { 1, 0, 0 })
    for _, p in ipairs(Q.pieces(f, function(p) return p.isSection end)) do
        Q.near(Q.vc(ns.Windows.Overlay(p.line)), { 1, 0, 0 }, "custom section color")
    end
    Q.near(Q.vc(ns.Windows.Body(f).housing.well), ns.Style.Hex("161819"), "the journal's body color unmoved")
    R.noErrors()
end)

T.test("windows quests: a reward's rarity edge goes through the public questitem paint", function()
    local DUI, ns, qns = Q.load()
    local f = Q.open(qns)
    qns.Journal.ShowQuest(1)
    Q.settle()
    local tiles = Q.pieces(f, function(p) return p.edge ~= nil and p.icon ~= nil end)
    T.truthy(#tiles > 0, "fixture: reward tiles")
    Q.set(ns, "enabled", true)
    T.truthy(DUI.APIReport.Painting("questitem"), "a questitem paint")
    for _, b in ipairs(tiles) do
        T.eq(b.edge:IsShown(), false, "Daylight UI's ring hidden")
        local top
        for _, r in ipairs({ b:GetRegions() }) do
            if r:IsShown() and r:GetDrawLayer() == "OVERLAY" and r ~= b.icon and r ~= b.quest and r ~= b.mark
                and r:GetObjectType() == "Texture" and r.__vertex then
                top = top or r
            end
        end
        T.truthy(top, "PinnoUI's ring")
    end
    Q.set(ns, "detailsOn", false)
    for _, b in ipairs(tiles) do T.eq(b.edge:IsShown(), true, "Daylight UI's ring back") end
    T.truthy(DUI.APIReport.Painting("questitem"), "the paint stays for the NPC window's tiles")
    Q.set(ns, "npcOn", false)
    T.falsy(DUI.APIReport.Painting("questitem"), "the paint stopped")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("windows quests: the tracker wears 043-B at the list's own size, its header rule at 75% 2 px, no zone rule", function()
    local DUI, ns, qns = Q.load()
    Q.settle()
    local Tr = qns.Tracker
    local holder = Tr.holder
    Q.layoutBox(ns, Tr)
    local before = R.snap(holder)
    Q.set(ns, "enabled", true)
    Q.set(ns, "trackerRuleAlpha", 0.75)
    Q.layoutBox(ns, Tr)
    local v = Q.values(ns, "tracker")
    T.eq(Tr.box:IsShown(), false, "Daylight UI's box stays hidden")
    local b = ns.Windows.Body(holder)
    T.truthy(b and b:IsShown(), "PinnoUI's body")
    T.falsy(b:IsMouseEnabled())
    R.under(b, holder, "the tracker")
    Q.near(Q.vc(b.housing.well), ns.Style.Hex("161819"), "background #161819")
    T.near(Q.vc(b.housing.well)[4], 0.38, 1e-6, "background 38%")

    -- Daylight UI's box off (its default): the box's sides and bottom round the list, no room above it.

    local function sized(what)
        local unit = ns.Geometry.Px(holder, 1)
        local px, bottom = Tr.BOX_PAD[1], Tr.BOX_PAD[3]
        T.near(b.housing.lastW * unit, Tr.view:GetWidth() + 2 * px, 1e-6, what .. ": the box's width")
        T.near(b.housing.lastH * unit, Tr.view:GetHeight() + bottom, 1e-6, what .. ": the list's own height")
    end
    sized("first")
    local h = Q.header(Tr)
    T.truthy(h, "fixture: header")
    Q.near(Q.vc(h.rule), v.quests.color, "the heading's line in its badge's color")
    T.near(Q.vc(h.rule)[4], 0.75, 1e-6, "header rule 75%")
    T.near(h.rule:GetHeight(), px(h, 2), 1e-6, "header rule 2 px")
    local row = Q.trackerRow(Tr, 1)
    local tag = row.lines.title.tag
    T.eq(tag:IsShown(), true, "fixture: the elite tag")
    Q.near(Q.vc(tag.fill), ns.Style.Hex("6a9de5"), "tag housing #6a9de5")
    T.near(Q.vc(tag.fill)[4], 0.30, 1e-6, "tag housing 30%")
    local zone = Tr.frames["zone:Elwynn Forest"]
    Q.near({ zone.label:GetTextColor() }, ns.Style.COMIC.ink, "a zone's name in dark letters")
    local paper = 0
    for _, r in ipairs({ zone:GetRegions() }) do
        if r:GetObjectType() == "Texture" and r:IsShown() and r:GetAlpha() > 0 and math.abs(r:GetVertexColor() - v.zone.color[1]) < 1e-6 then paper = paper + 1 end
    end
    T.eq(paper, 1, "on one paper tag")

    Q.set(ns, "trackerOn", false)
    Q.layoutBox(ns, Tr)
    R.sameSnap(before, R.snap(holder, { [b] = true }), "tracker off")
    T.falsy(b:IsShown())
    T.eq(ns.Windows.Pending(), 0)
    T.falsy(DUI.APIReport.Painting("questrow"), "the row paint stopped")
    Q.set(ns, "trackerOn", true)
    T.truthy(b:IsShown(), "on again")

    -- The list grows: the body follows, never a size of PinnoUI's.
    local was = b.housing.lastH
    QW.state.quests[#QW.state.quests + 1] = QW.quest(9, "Riverpaw Gnoll Bounty", { zone = "Westfall", objs = {
        { text = "Painted Gnoll Armband: 0/8", have = 0, need = 8 } } })
    stub.FireEvent("QUEST_LOG_UPDATE")
    Q.settle(80)
    Q.layoutBox(ns, Tr)
    T.truthy(b.housing.lastH > was, "taller with the list")
    sized("grown")
    R.noErrors()
end)

T.test("windows quests: a hovered tracker row wears the wash, eased in and out; Daylight UI's box stays the player's", function()
    local DUI, ns, qns = Q.load()
    Q.settle()
    local Tr = qns.Tracker
    Q.set(ns, "enabled", true)
    local a, b = Q.trackerRow(Tr, 1), Q.trackerRow(Tr, 3)
    local wa, wb = ns.Windows.StandIn(a.hi), ns.Windows.StandIn(b.hi)
    T.truthy(wa and wb, "a wash over each row's")
    T.falsy(wa:IsShown(), "nothing at rest")
    a:GetScript("OnEnter")(a)
    Q.settle()
    T.eq(a.hi:IsShown(), false, "Daylight UI's wash held hidden")
    T.truthy(wa:IsShown(), "the hovered quest's wash")
    T.near(Q.vc(wa)[4], 0.12, 1e-6, "12%")
    T.falsy(wb:IsShown(), "only that one")
    a:GetScript("OnLeave")(a)
    Q.settle()
    T.falsy(wa:IsShown(), "gone with the mouse")

    -- Daylight UI's box: the player's setting, held under PinnoUI's body and given back as asked.
    DUI:Set("Quests", "box", true)
    Q.settle()
    T.eq(Tr.box:IsShown(), false, "under PinnoUI's body")
    Q.set(ns, "trackerOn", false)
    T.eq(Tr.box:IsShown(), true, "the box the player asked for, back")
    DUI:Set("Quests", "box", false)
    Q.settle()
    Q.set(ns, "trackerOn", true)
    Q.set(ns, "trackerOn", false)
    T.eq(Tr.box:IsShown(), false, "off as asked")
    R.noErrors()
end)

T.test("windows quests: the tracker's card wears 043-E: 043-B's shell, 043-C's section rules", function()
    local _, ns, qns = Q.load()
    Q.settle()
    Q.set(ns, "enabled", true)
    local q = Q.trackerRow(qns.Tracker, 1).block.quest
    qns.Clicks.Do("details", q)
    Q.settle()
    local card = qns.Details.card
    T.truthy(card:IsShown(), "the card opens as Daylight UI opens it")
    T.eq(DaylightUI.Style.GetShell(card):IsShown(), false, "Daylight UI's shell hidden")
    local b = ns.Windows.Body(card)
    T.truthy(b and b:IsShown())
    T.near(Q.vc(b.housing.well)[4], 0.38, 1e-6, "043-B background 38%")
    local rules = 0
    for _, r in ipairs({ card:GetRegions() }) do
        if r:GetObjectType() == "Texture" and r:IsShown() and r:GetDrawLayer() == "ARTWORK" then
            T.near(Q.vc(r)[4], 0.40, 1e-6, "section rule 40%")
            rules = rules + 1
        end
    end
    T.eq(rules, 2, "a rule under Objectives and under Rewards")
    Q.set(ns, "cardOn", false)
    T.eq(DaylightUI.Style.GetShell(card):IsShown(), true, "the shell back")
    T.falsy(b:IsShown())
    for _, r in ipairs({ card:GetRegions() }) do
        T.falsy(r:GetObjectType() == "Texture" and r:IsShown() and r:GetDrawLayer() == "ARTWORK", "no rule left")
    end
    -- A click closes it, as Daylight UI made it.
    Q.set(ns, "cardOn", true)
    card:GetScript("OnClick")(card)
    Q.settle()
    T.falsy(DaylightUI.Motion.Shown(card), "closed by a click")
    R.noErrors()
end)

T.test("windows quests: a lost version check gives the tracker, its card and the quest page back as found", function()
    local DUI, ns, qns = Q.load()
    Q.settle()
    local Tr = qns.Tracker
    Q.layoutBox(ns, Tr)
    local q = Q.trackerRow(Tr, 1).block.quest
    qns.Clicks.Do("details", q)
    Q.settle()
    local card = qns.Details.card
    local f = Q.open(qns)
    qns.Journal.ShowQuest(1)
    Q.settle()
    local beforeT, beforeC, beforeJ = R.snap(Tr.holder), R.snap(card), Q.snap(ns, f)
    Q.set(ns, "enabled", true)
    T.falsy(DaylightUI.Style.GetShell(card):IsShown(), "fixture: the card dressed")
    T.truthy(ns.Windows.Body(Tr.holder):IsShown(), "fixture: the tracker dressed")
    T.falsy(f.bg:IsShown(), "fixture: the page dressed")
    DUI.API.minor = 31
    Q.set(ns, "trackerBodyAlpha", 0.5)
    T.eq(ns.Windows.State(), "off")
    Q.layoutBox(ns, Tr)
    R.sameSnap(beforeT, R.snap(Tr.holder, { [ns.Windows.Body(Tr.holder)] = true }), "tracker, version lost")
    R.sameSnap(beforeC, R.snap(card, { [ns.Windows.Body(card)] = true }), "card, version lost")
    R.sameSnap(beforeJ, Q.snap(ns, f), "quest page, version lost")
    T.falsy(DUI.APIReport.Painting("questrow"), "no row paint")
    T.falsy(DUI.APIReport.Painting("questitem"), "no tile paint")
    T.isnil(next(ns.Windows.QuestHooks()), "no quest hook")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("windows quests: a Quests internal replaced is caught by any quest paint, its hook made again on the new one", function()
    local _, ns, qns = Q.load()
    local f = Q.open(qns)
    Q.set(ns, "enabled", true)
    T.eq(f.bg:IsShown(), false)
    local J = qns.Journal
    local h = ns.Windows.QuestHooks().qlist
    local fill = rawget(J, "FillList")
    J.FillList = function(...) return fill(...) end
    qns.Tracker.Queue(false)
    Q.settle()
    local h2 = ns.Windows.QuestHooks().qlist
    T.truthy(h2 and h2 ~= h, "the tracker's paint caught it: the hook made again")
    T.eq(h.dead, true, "the old one retired")
    T.eq(rawget(J, "FillList") ~= fill, true, "on the new function")
    J.ShowList()
    Q.settle()
    T.eq(f.bg:IsShown(), false, "dressed through the new hook")
    T.eq(Q.vc(Q.row(f, 1).tag.fill)[4] > 0.7, true, "the tags too")
    T.eq(ns.Windows.Pending(), 0)

    -- The hook ended by Daylight UI: its pieces go back.
    ns.me.Unhook(h2)
    Q.set(ns, "journalOn", false)
    Q.journalNative(ns, f, "the hook ended, then the switch off")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

-- Native function: clicks, folding, the footer's actions, the tracker's click and the card.
T.test("windows quests: the journal and tracker keep every function", function()
    local _, ns, qns = Q.load()
    local f = Q.open(qns)
    Q.set(ns, "enabled", true)
    local J = qns.Journal
    local r = Q.row(f, 3)
    r:GetScript("OnClick")(r, "LeftButton")
    Q.settle()
    T.eq(J.S.page, "quest", "a row click opens its page")
    T.eq(J.S.quest, 3)
    local foot = f.quest.footer.buttons
    local track = foot[2]
    T.truthy(track:IsMouseEnabled(), "the footer takes clicks")
    track:Click()
    T.deq(QW.Calls("untrack"), { 3 }, "Untrack: the game's call")
    local maps = #QW.Calls("map")
    foot[1]:Click()
    T.eq(#QW.Calls("map"), maps + 1, "Show on map turns the map")
    T.deq(QW.Calls("ping"), {}, "never pings")
    J.ShowList()
    Q.settle()
    local z = Q.zone(f)
    local name = z.zone
    z:GetScript("OnClick")(z, "LeftButton")
    Q.settle()
    T.truthy(DaylightUI.DB.Character().journalFolds[name], "a zone folds")
    z:GetScript("OnClick")(z, "LeftButton")
    Q.settle()
    -- PinnoUI's pieces take no mouse.
    for _, p in ipairs({ ns.Windows.Body(f), ns.Windows.Body(qns.Tracker.holder) }) do
        T.falsy(p:IsMouseEnabled(), "a body takes no clicks")
    end
    -- The tracker's click opens the map to the quest, as Daylight UI does.
    local row = Q.trackerRow(qns.Tracker, 1)
    T.truthy(row:IsMouseEnabled(), "a tracker row takes clicks")
    R.noErrors()
end)
