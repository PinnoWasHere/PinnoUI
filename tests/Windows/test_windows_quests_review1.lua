local stub = require("stub")
local R = require("reach")
local Q = require("quests_world")
local QW = require("questworld")
local NW = require("npcworld")

-- Codex review 1 of p3-quests (docs/tasks/p3-quests-review1.md): each finding's case, on the
-- ordinary paths (1 to 10) and with the injected faults (11 to 14). Every check here fails on the
-- review's candidate (28f5b2a).

local function px(f, n) return DaylightUI.Pixel.Px(f, n) end

-- One frame of Daylight UI's motion at 30 Hz.
local function tick()
    stub.RunTimers()
    local m = DaylightUI.Motion.Driver()
    if m then stub.RunOnUpdate(m, 1 / 30) end
end

local function gradientOf(t)
    local g = t.__gradient
    if not g then return { "flat", t:GetVertexColor() } end
    return { g[2].r, g[2].g, g[2].b, g[2].a or 1, g[3].r, g[3].g, g[3].b, g[3].a or 1 }
end

local function sameList(a, b, what)
    T.eq(#a, #b, what .. ": as many values")
    for i = 1, #a do
        if type(a[i]) == "number" then T.near(b[i], a[i], 1e-6, what .. " [" .. i .. "]") else T.eq(b[i], a[i], what) end
    end
end

-- == 1. The journal's and the quest page's switches ==

T.test("quests review1 1: journal on, details off, a quest opened: the page shows Daylight UI's background", function()
    local _, ns, qns = Q.load()
    local f = Q.open(qns)
    Q.set(ns, "detailsOn", false)
    Q.set(ns, "enabled", true)
    Q.set(ns, "bodyAlpha", 0.13)
    T.eq(f.bg:IsShown(), false, "fixture: the list dressed")
    qns.Journal.ShowQuest(3)
    Q.settle()
    T.eq(f.bg:IsShown(), true, "Daylight UI's background on the quest page")
    T.eq(f.edge:IsShown(), true, "and its edge")
    local b = ns.Windows.Body(f)
    T.falsy(b and b:IsShown(), "no PinnoUI body on it")
    T.eq(ns.Windows.Pending(), 0)
    qns.Journal.ShowList()
    Q.settle()
    T.eq(f.bg:IsShown(), false, "the list dressed again")
    T.near(Q.vc(ns.Windows.Body(f).housing.well)[4], 0.13, 1e-6, "at the journal's background")
    R.noErrors()
end)

T.test("quests review1 1: details on, journal off, back to the list: the list shows Daylight UI's background", function()
    local _, ns, qns = Q.load()
    local f = Q.open(qns)
    qns.Journal.ShowQuest(3)
    Q.settle()
    Q.set(ns, "journalOn", false)
    Q.set(ns, "enabled", true)
    Q.set(ns, "bodyAlpha", 0.92)
    T.eq(f.bg:IsShown(), false, "fixture: the page dressed")
    qns.Journal.ShowList()
    Q.settle()
    T.eq(f.bg:IsShown(), true, "Daylight UI's background on the list")
    T.eq(f.edge:IsShown(), true, "and its edge")
    local b = ns.Windows.Body(f)
    T.falsy(b and b:IsShown(), "no PinnoUI body on it")
    T.eq(ns.Windows.Pending(), 0)
    qns.Journal.ShowQuest(3)
    Q.settle()
    T.near(Q.vc(ns.Windows.Body(f).housing.well)[4], 0.92, 1e-6, "the page dressed again at its own background")
    R.noErrors()
end)

-- == 2. NPC reward tiles ==

-- Every reward tile in frame f (a tile has edge, icon and spec).
local function tilesIn(f, out)
    out = out or {}
    for _, c in ipairs({ f:GetChildren() }) do
        if rawget(c, "edge") and rawget(c, "icon") and rawget(c, "spec") and c:IsVisible() then out[#out + 1] = c end
        tilesIn(c, out)
    end
    return out
end

T.test("quests review1 2: quest details never touch the NPC window's reward tiles", function()
    local DUI, ns = stub.LoadPlugin({ module = true, quests = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        QW.world({ quests = Q.QUESTS, zone = "Elwynn Forest", map = true })()
        NW.world({})()
    end })
    stub.RunTimers()
    Q.set(ns, "npcOn", false)
    Q.set(ns, "enabled", true)
    T.truthy(DUI.APIReport.Painting("questitem"), "fixture: quest details dressing")
    NW.Quest("DETAIL", NW.Candles())
    Q.settle()
    local tiles = tilesIn(DaylightUINpc)
    T.truthy(#tiles >= 3, "fixture: the NPC window's reward tiles")
    Q.set(ns, "enabled", false)
    local before = {}
    for i, b in ipairs(tiles) do before[i] = R.snap(b) end
    Q.set(ns, "enabled", true)
    Q.settle()
    for i, b in ipairs(tiles) do
        T.eq(b.edge:IsShown(), true, "the NPC tile keeps Daylight UI's ring")
        R.sameSnap(before[i], R.snap(b), "NPC tile " .. i)
    end
    Q.set(ns, "rarityAlpha", 0)
    Q.set(ns, "raritySize", 3)
    NW.Quest("DETAIL", NW.Candles())
    Q.settle()
    for i, b in ipairs(tilesIn(DaylightUINpc)) do
        T.eq(b.edge:IsShown(), true, "a details setting leaves it")
        if before[i] then R.sameSnap(before[i], R.snap(b), "NPC tile " .. i .. " after a details setting") end
    end
    R.noErrors()
end)

-- == 3. The tracker's body under the fold tab ==

T.test("quests review1 3: the tracker's body reaches above the list only as far as Daylight UI keeps clear", function()
    local DUI, ns, qns = Q.load()
    Q.settle()
    local Tr = qns.Tracker
    local viewPoints = { Tr.view:GetPoint(1) }
    local holderPoints = { Tr.holder:GetPoint(1) }
    Q.set(ns, "enabled", true)
    T.truthy(ns.Daylight.Setting("Quests", "box") ~= true, "fixture: Daylight UI's box off")
    T.near(Q.bodyTop(ns, Tr), 0, 1e-9, "box off: nothing above the list (the fold tab's room)")
    DUI:Set("Quests", "box", true)
    Q.settle()
    T.near(Q.bodyTop(ns, Tr), Tr.BOX_PAD[2], 1e-9, "box on: the box's top pad, which Daylight UI keeps clear")
    DUI:Set("Quests", "box", false)
    Q.settle()
    T.near(Q.bodyTop(ns, Tr), 0, 1e-9, "box off again")
    T.deq({ Tr.view:GetPoint(1) }, viewPoints, "the list is never moved")
    T.deq({ Tr.holder:GetPoint(1) }, holderPoints, "nor its holder")
    R.noErrors()
end)

-- == 4. Hover washes, frame by frame ==

-- The wash's alpha at each frame from the call on: Daylight UI's own (windows off) and PinnoUI's.
local function trace(surface, hoverAt)
    local out = {}
    for _, dressed in ipairs({ false, true }) do
        local _, ns, qns = Q.load()
        local row
        if surface == "journal" then
            local f = Q.open(qns)
            row = Q.row(f, 3)
        else
            Q.settle()
            row = Q.trackerRow(qns.Tracker, 1)
        end
        if dressed then Q.set(ns, "enabled", true) end
        local function read()
            if not dressed then return row.hi:IsShown() and row.hi:GetAlpha() or 0 end
            T.eq(row.hi:IsShown(), false, "Daylight UI's wash held hidden")
            local s = ns.Windows.StandIn(row.hi)
            return s:IsShown() and Q.vc(s)[4] or 0
        end
        local seq = {}
        hoverAt(row, function() seq[#seq + 1] = read() end)
        out[dressed and "dressed" or "native"] = seq
    end
    return out
end

local function leaves(row, rec)
    row:GetScript("OnEnter")(row)
    Q.settle()
    rec()
    row:GetScript("OnLeave")(row)
    for _ = 1, 7 do
        rec()
        tick()
    end
end

local function interrupted(row, rec)
    row:GetScript("OnEnter")(row)
    tick()
    tick()
    rec()
    row:GetScript("OnLeave")(row)
    for _ = 1, 6 do
        rec()
        tick()
    end
    row:GetScript("OnEnter")(row)
    for _ = 1, 6 do
        rec()
        tick()
    end
end

for _, surface in ipairs({ "journal", "tracker" }) do
    for name, gesture in pairs({ ["a leave fades out"] = leaves, ["an interrupted ease starts where it was"] = interrupted }) do
        T.test("quests review1 4: the " .. surface .. "'s hover wash: " .. name .. ", as Daylight UI's at each frame", function()
            local t = trace(surface, gesture)
            local top, layer = DaylightUI.Win.Parts.HI[4], 0.12
            T.truthy(#t.native > 5, "fixture: frames")
            local between = false
            for i, a in ipairs(t.native) do
                T.near(t.dressed[i], a / top * layer, 1e-6, ("frame %d: native %.4f"):format(i, a))
                if a > 0.001 and a < top - 0.001 then between = true end
            end
            T.truthy(between, "fixture: frames between rest and top")
            R.noErrors()
        end)
    end
end

-- == 5. A finished objective shy of a full bar ==

local DONE_QUEST = QW.quest(5, "Gnoll Paws", { zone = "Elwynn Forest", level = 9, objs = {
    { text = "Gnoll Paw: 2/3", have = 2, need = 3, done = true }, { text = "Ore: 1/4", have = 1, need = 4 } } })

local function doneWorld()
    local quests = {}
    for i, q in ipairs(Q.QUESTS) do quests[i] = q end
    quests[#quests + 1] = DONE_QUEST
    local _, ns, qns = Q.load({ quests = quests })
    local f = Q.open(qns)
    qns.Journal.ShowQuest(5)
    Q.settle()
    local fills = {}
    for _, p in ipairs(Q.pieces(f, function(p) return p.bar ~= nil and p.bar:IsShown() end)) do
        fills[#fills + 1] = { p.bar.fill, gradientOf(p.bar.fill) }
    end
    T.eq(#fills, 2, "fixture: two bars")
    return ns, qns, f, fills
end

local function fillsBack(fills, what)
    for i, e in ipairs(fills) do sameList(e[2], gradientOf(e[1]), what .. ", bar " .. i) end
end

T.test("quests review1 5: a finished objective's bar goes back in Daylight UI's ready pair, page hidden, details off", function()
    local ns, qns, _, fills = doneWorld()
    Q.set(ns, "enabled", true)
    qns.Journal.ShowList()
    Q.settle()
    Q.set(ns, "detailsOn", false)
    fillsBack(fills, "details off")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("quests review1 5: a finished objective's bar goes back as recorded on a lost version, page hidden", function()
    local ns, qns, _, fills = doneWorld()
    Q.set(ns, "enabled", true)
    qns.Journal.ShowList()
    Q.settle()
    DaylightUI.API.minor = 31
    Q.set(ns, "bodyAlpha", 0.5)
    T.eq(ns.Windows.State(), "off")
    fillsBack(fills, "version lost")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

-- == 6. Reward quality ==

T.test("quests review1 6: a reward's ring takes the quality Daylight UI has, and the game's once it sends the item", function()
    local quests = {}
    for i, q in ipairs(Q.QUESTS) do quests[i] = q end
    quests[#quests + 1] = QW.quest(6, "Unknown Spoils", { zone = "Elwynn Forest", rewards = {
        { name = "Mystery Box", icon = 3, count = 1, itemID = 106 } } })
    local _, ns, qns = Q.load({ quests = quests })
    local f = Q.open(qns)
    Q.set(ns, "enabled", true)
    qns.Journal.ShowQuest(1)
    Q.settle()
    local green = { DaylightUI.Win.Parts.QualityColor(2) }
    local rings = 0
    for _, b in ipairs(Q.pieces(f, function(p) return rawget(p, "edge") and rawget(p, "spec") end)) do
        T.eq(b.edge:IsShown(), false, "fixture: dressed")
        for _, r in ipairs({ b:GetRegions() }) do
            if r ~= b.edge and r ~= b.icon and r:IsShown() and r:GetDrawLayer() == "OVERLAY" and r:GetObjectType() == "Texture"
                and r.__vertex and r ~= rawget(b, "quest") and r ~= rawget(b, "mark") then
                Q.near(Q.vc(r), green, "Daylight UI's quality 2 color, the game's cache empty")
                rings = rings + 1
            end
        end
    end
    T.truthy(rings >= 4, "fixture: rings")

    qns.Journal.ShowQuest(6)
    Q.settle()
    local tile = Q.pieces(f, function(p) return rawget(p, "edge") and rawget(p, "spec") end)[1]
    local function ring()
        for _, r in ipairs({ tile:GetRegions() }) do
            if r ~= tile.edge and r ~= tile.icon and r:IsShown() and r:GetDrawLayer() == "OVERLAY"
                and r:GetObjectType() == "Texture" and r.__vertex and r ~= rawget(tile, "quest") and r ~= rawget(tile, "mark") then
                return r
            end
        end
    end
    Q.near(Q.vc(ring()), Q.values(ns, "details").rarity.color, "not known: the layer's own")
    stub.SetItems({ [106] = { id = 106, quality = 3 } })
    stub.FireEvent("GET_ITEM_INFO_RECEIVED", 106, true)
    stub.RunTimers()
    Q.near(Q.vc(ring()), { C_Item.GetItemQualityColor(3) }, "the game's quality once it sends the item")
    stub.items = nil
    R.noErrors()
end)

-- == 7. Footer buttons' hover ==

-- Whether PinnoUI's hover tint shows on footer button b.
local function tinted(_, b)
    for _, c in ipairs({ b:GetChildren() }) do
        if rawget(c, "tint") then return c.tint:IsShown() and c:IsShown() end
    end
    error("no PinnoUI housing on the button")
end

T.test("quests review1 7: a footer button's hover is cleared as the page hides and read again as it is reused", function()
    local _, ns, qns = Q.load()
    local f = Q.open(qns)
    Q.set(ns, "enabled", true)
    qns.Journal.ShowQuest(3)
    Q.settle()
    local track = f.quest.footer.buttons[2]
    track:GetScript("OnEnter")(track)
    T.truthy(tinted(ns, track), "fixture: hovered")
    qns.Journal.ShowList()
    Q.settle()
    qns.Journal.ShowQuest(1)
    Q.settle()
    T.falsy(tinted(ns, track), "no tint on a button the pointer left as the page hid")

    -- Hovered while the page's switch is off, left, the switch on again.
    track:GetScript("OnEnter")(track)
    Q.set(ns, "detailsOn", false)
    track:GetScript("OnLeave")(track)
    Q.set(ns, "detailsOn", true)
    T.falsy(tinted(ns, track), "no tint after the switch came back")
    R.noErrors()
end)

T.test("quests review1 7: a disabled footer button takes no hover tint", function()
    local _, ns, qns = Q.load()
    local f = Q.open(qns)
    Q.set(ns, "enabled", true)
    qns.Journal.ShowQuest(3)
    Q.settle()
    local off
    for _, b in ipairs(f.quest.footer.buttons) do
        if b:IsShown() and not b:IsEnabled() then off = b end
    end
    T.truthy(off, "fixture: a disabled button (Share, not in a group)")
    off:GetScript("OnEnter")(off)
    T.falsy(tinted(ns, off), "no tint")
    R.noErrors()
end)

-- == 11. Quest callbacks under PinnoUI's guard ==

T.test("quests review1 11: a refused header rule height in a tracker paint is tried again", function()
    local _, ns, qns = Q.load()
    Q.settle()
    Q.set(ns, "enabled", true)
    local Tr = qns.Tracker
    local h = Q.header(Tr)
    local want = px(h, 2)
    T.near(h.rule:GetHeight(), want, 1e-6, "fixture: 2 px")
    local refused = 0
    h.rule.SetHeight = function(self, v)
        local src = debug.getinfo(2, "S").source
        if refused == 0 and src:find("Windows%.lua") then
            refused = 1
            error("refused")
        end
        return getmetatable(self).__index(self, "SetHeight")(self, v)
    end
    qns.Tracker.Queue(false)
    Q.settle()
    T.eq(refused, 1, "fixture: refused once")
    T.near(h.rule:GetHeight(), want, 1e-6, "tried again: 2 px")
    T.eq(ns.Windows.Pending(), 0)
    wipe(stub.errors)
end)

T.test("quests review1 11: a raising read of the tracker's content stays inside PinnoUI's guard", function()
    local _, ns, qns = Q.load()
    Q.settle()
    Q.set(ns, "enabled", true)
    local content = qns.Tracker.content
    content.GetChildren = function() error("refused") end
    local ok, err = pcall(ns.Windows.Repaint)
    T.truthy(ok, "Repaint does not raise: " .. tostring(err))
    content.GetChildren = nil
    Q.settle()
    T.eq(ns.Windows.Pending(), 0, "tried again")
    wipe(stub.errors)
end)

-- == 12. Quest internals lost while dressed ==

T.test("quests review1 12: a missing Details.Show ends every quest hook and paint; nothing stays dressed", function()
    local DUI, ns, qns = Q.load()
    Q.settle()
    -- The NPC window's routes share qlight and the tile paint (docs/tasks/p3-parts-npc.yaml): its
    -- switch is off here, so the quest routes stand alone.

    Q.set(ns, "npcOn", false)
    -- Professions, the Spellbook, Guild, Social and every window outside the 14 share qlight too.
    Q.set(ns, "otherOn", false)
    Q.set(ns, "craftOn", false)
    Q.set(ns, "bookOn", false)
    Q.set(ns, "guildOn", false)
    Q.set(ns, "socialOn", false)
    local Tr = qns.Tracker
    local tag = Q.trackerRow(Tr, 1).lines.title.tag.fill
    local native = Q.vc(tag)
    Q.set(ns, "enabled", true)
    T.near(Q.vc(tag)[4], 0.30, 1e-6, "fixture: the tag dressed")
    qns.Details.Show = nil
    qns.Tracker.Queue(false)
    Q.settle()
    T.isnil(next(ns.Windows.QuestHooks()), "no quest hook")
    T.isnil(next(ns.Windows.QuestPaints()), "no quest paint")
    T.falsy(DUI.APIReport.Painting("questrow"), "the row paint stopped")
    T.falsy(DUI.APIReport.Painting("questitem"), "the tile paint stopped")
    sameList(native, Q.vc(tag), "the tag as Daylight UI drew it")
    local f = Q.open(qns)
    qns.Journal.ShowQuest(1)
    Q.settle()
    for _, b in ipairs(Q.pieces(f, function(p) return rawget(p, "edge") and rawget(p, "spec") end)) do
        T.eq(b.edge:IsShown(), true, "a quest opened after: Daylight UI's ring")
    end
    T.eq(f.bg:IsShown(), true, "Daylight UI's background")
    T.eq(ns.Windows.Pending(), 0)
    wipe(stub.errors)
end)

T.test("quests review1 12: a missing Look.PaintTexture gives the dressed bodies back", function()
    local _, ns, qns = Q.load()
    Q.settle()
    -- The NPC window's routes share qlight and the tile paint (docs/tasks/p3-parts-npc.yaml): its
    -- switch is off here, so the quest routes stand alone.

    Q.set(ns, "npcOn", false)
    -- Professions, the Spellbook, Guild, Social and every window outside the 14 share qlight too.
    Q.set(ns, "otherOn", false)
    Q.set(ns, "craftOn", false)
    Q.set(ns, "bookOn", false)
    Q.set(ns, "guildOn", false)
    Q.set(ns, "socialOn", false)
    local f = Q.open(qns)
    Q.set(ns, "enabled", true)
    T.eq(f.bg:IsShown(), false, "fixture: the journal dressed")
    T.truthy(ns.Windows.Body(qns.Tracker.holder):IsShown(), "fixture: the tracker dressed")
    qns.Look.PaintTexture = nil
    qns.Journal.ShowList()
    Q.settle()
    T.eq(f.bg:IsShown(), true, "the journal's own background")
    T.falsy(ns.Windows.Body(f):IsShown(), "no journal body")
    T.falsy(ns.Windows.Body(qns.Tracker.holder):IsShown(), "no tracker body")
    T.isnil(next(ns.Windows.QuestHooks()), "no quest hook")
    T.eq(ns.Windows.Pending(), 0)
    wipe(stub.errors)
end)

-- == 13. The card's shell accessor ==

T.test("quests review1 13: without Style.GetShell the card keeps its own shell and PinnoUI draws nothing on it", function()
    local _, ns, qns = Q.load()
    Q.settle()
    qns.Clicks.Do("details", Q.trackerRow(qns.Tracker, 1).block.quest)
    Q.settle()
    local card = qns.Details.card
    local shell = DaylightUI.Style.GetShell(card)
    T.truthy(card:IsShown() and shell:IsShown(), "fixture: the card open in its shell")
    DaylightUI.Style.GetShell = nil
    Q.set(ns, "enabled", true)
    T.eq(shell:IsShown(), true, "the shell stays")
    local b = ns.Windows.Body(card)
    T.falsy(b and b:IsShown(), "no PinnoUI body")
    for _, r in ipairs({ card:GetRegions() }) do
        T.falsy(r:GetObjectType() == "Texture" and r:IsShown() and r:GetDrawLayer() == "ARTWORK", "no rule")
    end
    T.eq(ns.Windows.Pending(), 0)
    wipe(stub.errors)
end)

-- == 14. Secret values ==

T.test("quests review1 14: a hover wash whose alpha is secret as the windows come on is left as it is", function()
    local _, ns, qns = Q.load()
    local f = Q.open(qns)
    local r = Q.row(f, 3)
    r:GetScript("OnEnter")(r)
    Q.settle()
    T.eq(r.hi:IsShown(), true, "fixture: lit")
    r.hi.GetAlpha = function() return stub.Secret(0.06) end
    Q.set(ns, "enabled", true)
    T.eq(r.hi:IsShown(), true, "Daylight UI's wash stays")
    local s = ns.Windows.StandIn(r.hi)
    T.falsy(s and s:IsShown(), "no PinnoUI wash over it")
    R.noErrors()
end)

T.test("quests review1 14: an objective bar's secret value is never compared", function()
    local _, ns, qns = Q.load()
    local f = Q.open(qns)
    qns.Journal.ShowQuest(3)
    Q.settle()
    local bar = Q.pieces(f, function(p) return p.bar ~= nil and p.bar:IsShown() end)[1].bar
    local before = gradientOf(bar.fill)
    local SECRET = 0.4242
    bar:SetValue(SECRET)
    local is = _G.issecretvalue
    _G.issecretvalue = function(v) return v == SECRET or is(v) end
    local ok, painted = pcall(ns.Daylight.Windows.Quests.PaintObjBar, bar, false)
    _G.issecretvalue = is
    T.truthy(ok, tostring(painted))
    T.eq(painted, false, "not painted from a value it cannot read")
    sameList(before, gradientOf(bar.fill), "the fill as it was")
    R.noErrors()
end)
