local stub = require("stub")
local R = require("reach")
local Q = require("quests_world")
local QW = require("questworld")
local NW = require("npcworld")
require("former_look").Use()

-- Codex review 2 of p3-quests (docs/tasks/p3-quests-review2.md): each finding's case. Every check
-- here fails on the review's candidate (dcfce52).

local function copy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = copy(v) end
    return out
end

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

-- == 1. NPC reward tiles with no journal page ==

-- The quest world and the NPC world. o.map: the world map and its quest panel (default true);
-- o.saved: DaylightUIDB at login.
local function npcLoad(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, quests = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        if o.saved then _G.DaylightUIDB = o.saved end
        QW.world({ quests = Q.QUESTS, zone = "Elwynn Forest", map = o.map ~= false })()
        NW.world({})()
    end })
    stub.RunTimers()
    return DUI, ns, stub.quests
end

-- DaylightUIDB with Daylight UI's journal off, as a later login finds it.
local function journalOffDB()
    local DUI = npcLoad()
    DUI:Set("Quests", "journal", false)
    stub.RunTimers()
    return copy(_G.DaylightUIDB)
end

-- Every reward tile shown in frame f (a tile has edge, icon and spec).
local function tilesIn(f, out)
    out = out or {}
    if not f then return out end
    for _, c in ipairs({ f:GetChildren() }) do
        if rawget(c, "edge") and rawget(c, "icon") and rawget(c, "spec") and c:IsVisible() then out[#out + 1] = c end
        tilesIn(c, out)
    end
    return out
end

local function npcTiles() return tilesIn(_G.DaylightUINpcScene, tilesIn(_G.DaylightUINpc)) end

local PAGES = { DETAIL = 4, PROGRESS = 1, COMPLETE = 4 }

-- The NPC window's tiles on each quest page keep Daylight UI's ring while quest details dress
-- with its rarity at 0, through a rarity change.
local function npcPagesNative(DUI, ns, what)
    for mode, n in pairs(PAGES) do
        local q = NW.Candles({ rewards = { { name = "Pouch", quality = 1 } } })
        NW.Quest(mode, q)
        Q.settle()
        local tiles = npcTiles()
        T.eq(#tiles, n, what .. " " .. mode .. ": fixture: tiles")
        Q.set(ns, "rarityAlpha", 0.5)
        for i, b in ipairs(tiles) do
            T.eq(b.edge:IsShown(), true, what .. " " .. mode .. " tile " .. i .. ": Daylight UI's ring")
        end
        Q.set(ns, "rarityAlpha", 0)
        NW.Escape()
        Q.settle()
    end
end

for _, look in ipairs({ "window", "immersive" }) do
    T.test("quests review2 1: journal off at login, NPC window off: the NPC's " .. look .. " tiles keep Daylight UI's rings", function()
        local saved = journalOffDB()
        local DUI, ns = npcLoad({ saved = saved })
        T.isnil(ns.Daylight.Windows.Quests.Journal(), "fixture: no journal built")
        DUI:Set("Npc", "look", look)
        Q.set(ns, "npcOn", false)
        Q.set(ns, "rarityAlpha", 0)
        Q.set(ns, "enabled", true)
        T.truthy(DUI.APIReport.Painting("questitem"), "fixture: quest details dressing")
        npcPagesNative(DUI, ns, look)
        T.eq(ns.Windows.Pending(), 0)
        R.noErrors()
    end)

    T.test("quests review2 1: no map panel, NPC window off: the NPC's " .. look .. " tiles keep Daylight UI's rings", function()
        local DUI, ns = npcLoad({ map = false })
        T.isnil(ns.Daylight.Windows.Quests.Journal(), "fixture: no journal built")
        DUI:Set("Npc", "look", look)
        Q.set(ns, "npcOn", false)
        Q.set(ns, "rarityAlpha", 0)
        Q.set(ns, "enabled", true)
        npcPagesNative(DUI, ns, look)
        R.noErrors()
    end)
end

T.test("quests review2 1: the journal built late: the NPC's tiles stay Daylight UI's through a rarity change", function()
    local saved = journalOffDB()
    local DUI, ns = npcLoad({ saved = saved })
    Q.set(ns, "npcOn", false)
    Q.set(ns, "rarityAlpha", 0)
    Q.set(ns, "enabled", true)
    NW.Quest("COMPLETE", NW.Candles({ rewards = { { name = "Pouch", quality = 1 } } }))
    Q.settle()
    local tiles = npcTiles()
    T.eq(#tiles, 4, "fixture: tiles")
    DUI:Set("Quests", "journal", true)
    Q.settle()
    T.truthy(ns.Daylight.Windows.Quests.Journal(), "fixture: the journal built")
    Q.set(ns, "rarityAlpha", 0.5)
    Q.set(ns, "rarityAlpha", 0)
    for i, b in ipairs(tiles) do T.eq(b.edge:IsShown(), true, "tile " .. i .. ": Daylight UI's ring") end
    R.noErrors()
end)

-- A tile PinnoUI dressed on the journal's page that leaves it is given back at the next redraw
-- and at the next item update, never dressed from the cache.
T.test("quests review2 1: a cached journal tile that left the page is given back, not redrawn", function()
    local _, ns, qns = Q.load({ version = "3.4" })
    local f = Q.open(qns)
    Q.set(ns, "enabled", true)
    qns.Journal.ShowQuest(1)
    Q.settle()
    local tile = Q.pieces(f, function(p) return rawget(p, "edge") and rawget(p, "spec") end)[1]
    T.eq(tile.edge:IsShown(), false, "fixture: dressed")
    tile:SetParent(UIParent)
    Q.set(ns, "rarityAlpha", 0.5)
    T.eq(tile.edge:IsShown(), true, "a rarity change gives it back")
    tile:SetParent(f.quest)
    Q.settle()
    local other = Q.pieces(f, function(p) return rawget(p, "edge") and rawget(p, "spec") end)[2]
    T.eq(other.edge:IsShown(), false, "fixture: another dressed")
    other:SetParent(UIParent)
    stub.FireEvent("GET_ITEM_INFO_RECEIVED", nil, true)
    stub.RunTimers()
    T.eq(other.edge:IsShown(), true, "an item update gives it back")
    other:SetParent(f.quest)
    R.noErrors()
end)

-- == 2. Objective restoration bound to the painted fill ==

local DONE_QUEST = QW.quest(5, "Gnoll Paws", { zone = "Elwynn Forest", level = 9, objs = {
    { text = "Gnoll Paw: 2/3", have = 2, need = 3, done = true }, { text = "Ore: 1/4", have = 1, need = 4 } } })

-- Quest 5 open, each bar's fill as Daylight UI drew it, then the windows on.
local function doneWorld()
    local quests = {}
    for i, q in ipairs(Q.QUESTS) do quests[i] = q end
    quests[#quests + 1] = DONE_QUEST
    local _, ns, qns = Q.load({ quests = quests, version = "3.4" })
    local f = Q.open(qns)
    qns.Journal.ShowQuest(5)
    Q.settle()
    local fills = {}
    for _, p in ipairs(Q.pieces(f, function(p) return p.bar ~= nil and p.bar:IsShown() end)) do
        fills[#fills + 1] = { p.bar.fill, gradientOf(p.bar.fill) }
    end
    T.eq(#fills, 2, "fixture: two bars")
    Q.set(ns, "enabled", true)
    return ns, qns, f, fills
end

local function questObjs(id)
    for _, q in ipairs(QW.state.quests) do if q.id == id then return q.objs end end
end

local CHANGES = {
    reorder = function(o) o[1], o[2] = o[2], o[1] end,
    ["insert a text objective first"] = function(o) table.insert(o, 1, { text = "Speak to Marshal", done = true }) end,
    ["remove the first"] = function(o) table.remove(o, 1) end,
    ["complete the second"] = function(o) o[2].done, o[2].have = true, 4 end,
}

for name, change in pairs(CHANGES) do
    T.test("quests review2 2: " .. name .. " on a closed page, then an unrelated switch: the fills go back as painted", function()
        local ns, qns, _, fills = doneWorld()
        QW.ShowLog(false)
        Q.settle()
        change(questObjs(5))
        stub.FireEvent("QUEST_LOG_UPDATE")
        Q.settle()
        Q.set(ns, "cardOn", false)
        Q.set(ns, "detailsOn", false)
        for i, e in ipairs(fills) do sameList(e[2], gradientOf(e[1]), name .. ", bar " .. i) end
        T.eq(ns.Windows.Pending(), 0)
        T.truthy(qns.Journal.S.quest == 5, "fixture: the page kept its quest")
        R.noErrors()
    end)
end

-- == 3. A surface switched on during Daylight UI's hover ease ==

-- The wash's alpha at each frame after the gesture: Daylight UI's own (the windows off), and
-- PinnoUI's with the surface's switch turned on one frame into the ease.
local function midTween(surface, exit)
    local out = {}
    for _, dressed in ipairs({ false, true }) do
        local _, ns, qns = Q.load({ version = "3.4" })
        local row
        if surface == "journal" then
            row = Q.row(Q.open(qns), 3)
        else
            Q.settle()
            row = Q.trackerRow(qns.Tracker, 1)
        end
        local switch = surface .. "On"
        if dressed then
            Q.set(ns, switch, false)
            Q.set(ns, "enabled", true)
        end
        if exit then
            row:GetScript("OnEnter")(row)
            Q.settle()
        end
        row:GetScript(exit and "OnLeave" or "OnEnter")(row)
        tick()
        if dressed then R.set(ns, switch, true) end
        local seq = {}
        for _ = 1, 12 do
            if dressed then
                T.eq(row.hi:IsShown(), false, "Daylight UI's wash held hidden")
                local s = ns.Windows.StandIn(row.hi)
                seq[#seq + 1] = s and s:IsShown() and Q.vc(s)[4] or 0
            else
                seq[#seq + 1] = row.hi:IsShown() and row.hi:GetAlpha() or 0
            end
            tick()
        end
        out[dressed and "dressed" or "native"] = seq
        R.noErrors()
    end
    return out
end

for _, surface in ipairs({ "journal", "tracker" }) do
    for _, exit in ipairs({ false, true }) do
        local what = exit and "exit" or "entrance"
        T.test("quests review2 3: the " .. surface .. " switched on during the hover's " .. what .. " follows it to its end", function()
            local t = midTween(surface, exit)
            local top = DaylightUI.Win.Parts.HI[4]
            local between = false
            for i, a in ipairs(t.native) do
                T.near(t.dressed[i], a / top * 0.12, 1e-6, ("frame %d: native %.4f"):format(i, a))
                if a > 0.001 and a < top - 0.001 then between = true end
            end
            T.truthy(between, "fixture: frames inside the ease")
            T.near(t.dressed[#t.dressed], exit and 0 or 0.12, 1e-6, "at its end")
        end)
    end
end

-- == 4. A pooled tracker frame taken by a quest-offer popup ==

T.test("quests review2 4: a tracker row's frame reused by a quest-offer popup drops PinnoUI's dressing", function()
    local DUI, ns = stub.LoadPlugin({ module = true, quests = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        QW.world({ quests = Q.QUESTS, zone = "Elwynn Forest", map = true, titles = { [77] = "The Defias Brotherhood" } })()
    end })
    stub.RunTimers()
    Q.settle()
    local Tr = stub.quests.Tracker
    Q.set(ns, "enabled", true)
    local row = Q.trackerRow(Tr, 1)
    T.truthy(ns.Windows.StandIn(row.hi), "fixture: the row's wash held")
    for _, q in ipairs(QW.state.quests) do if q.id == 1 then q.watched = false end end
    stub.FireEvent("QUEST_WATCH_LIST_CHANGED")
    Q.settle()
    T.isnil(Tr.frames["quest:1"], "fixture: untracked")
    QW.state.popups = { { 77, "OFFER" } }
    stub.FireEvent("QUEST_FINISHED")
    Q.settle()
    local pop = Tr.frames["popup:77"]
    T.truthy(pop == row, "fixture: the popup took the pooled frame")
    local s = ns.Windows.StandIn(pop.hi)
    pop:GetScript("OnEnter")(pop)
    Q.settle()
    T.eq(pop.hi:IsShown(), true, "Daylight UI's own wash on the popup")
    T.near(pop.hi:GetAlpha(), DUI.Win.Parts.HI[4], 1e-6, "at Daylight UI's own top")
    T.falsy(s and s:IsShown(), "no PinnoUI wash over it")
    Q.set(ns, "hoverAlpha", 0)
    T.eq(pop.hi:IsShown(), true, "a tracker hover setting leaves it")
    pop:GetScript("OnLeave")(pop)
    Q.settle()
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)


-- == 5. The footer's 043-C states ==

-- PinnoUI's housing under footer button b.
local function housing(b)
    for _, c in ipairs({ b:GetChildren() }) do if rawget(c, "tint") and rawget(c, "edges") then return c end end
    error("no PinnoUI housing on the button")
end

local function edgeIs(o, k, rgb, a, what)
    local t = o.edges[k]
    T.eq(t:IsShown(), true, what .. ": " .. k .. " edge shown")
    Q.near(Q.vc(t), rgb, what .. ": " .. k .. " edge color")
    T.near(Q.vc(t)[4], a, 1e-6, what .. ": " .. k .. " edge opacity")
end

T.test("quests review2 5: the primary action's top edge, the hover's full accent border, the disabled housing at 42%", function()
    local _, ns, qns = Q.load({ version = "3.4" })
    local f = Q.open(qns)
    Q.set(ns, "enabled", true)
    qns.Journal.ShowQuest(3)
    Q.settle()
    local v = Q.values(ns, "details")
    local buttons = f.quest.footer.buttons
    local show, track = buttons[1], buttons[2]
    T.truthy(show.main, "fixture: Show on map is the primary action")
    local o = housing(show)
    edgeIs(o, "top", ns.Style.WindowPigment(), 1, "primary")
    for _, k in ipairs({ "bottom", "left", "right" }) do edgeIs(o, k, v.buttonEdge.color, 0.45, "primary") end
    local ot = housing(track)
    edgeIs(ot, "top", v.buttonEdge.color, 0.45, "not primary")

    -- Hover: the whole border in the full accent, over the primary edge too.
    for _, b in ipairs({ show, track }) do
        b:GetScript("OnEnter")(b)
        local h = housing(b)
        for _, k in ipairs({ "top", "bottom", "left", "right" }) do edgeIs(h, k, v.lit.color, 1, "hovered") end
        T.near(Q.vc(h.tint)[4], 0.12, 1e-6, "hover tint")
        b:GetScript("OnLeave")(b)
        T.near(Q.vc(h.edges.left)[4], 0.45, 1e-6, "left: the resting border again")
    end
    edgeIs(o, "top", ns.Style.WindowPigment(), 1, "primary after the hover")

    -- Disabled: the housing at 42%, no hover border.
    local off
    for _, b in ipairs(buttons) do if b:IsShown() and not b:IsEnabled() then off = b end end
    T.truthy(off, "fixture: a disabled button")
    local od = housing(off)
    T.near(Q.vc(od.well)[4], v.button.alpha * 0.42, 1e-6, "disabled housing at 42%")
    T.near(Q.vc(o.well)[4], v.button.alpha, 1e-6, "an enabled one whole")
    off:GetScript("OnEnter")(off)
    T.near(Q.vc(od.edges.left)[4], 0.45 * 0.42, 1e-6, "no hover border on a disabled button")
    off:GetScript("OnLeave")(off)

    -- Their own layers: 0 leaves the button border, a custom color replaces the accent.
    Q.set(ns, "buttonPrimaryAlpha", 0)
    edgeIs(o, "top", v.buttonEdge.color, 0.45, "primary at 0")
    Q.set(ns, "litSource", "custom")
    Q.set(ns, "litColor", { 0.1, 0.2, 0.3 })
    Q.set(ns, "litAlpha", 0.6)
    track:GetScript("OnEnter")(track)
    edgeIs(ot, "right", { 0.1, 0.2, 0.3 }, 0.6, "custom hover border")
    track:GetScript("OnLeave")(track)
    Q.set(ns, "detailsOn", false)
    T.falsy(o:IsShown(), "switch off: no housing")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

-- == 6. The card's shell, held by reference ==

-- Whether PinnoUI's Windows.lua is on the stack (its calls run through PinnoUI's guard).
local function fromWindows() return debug.traceback():find("PinnoUI[/\\]Windows[/\\]Windows%.lua") ~= nil end

local function openCard(qns)
    qns.Clicks.Do("details", Q.trackerRow(qns.Tracker, 1).block.quest)
    Q.settle()
    return qns.Details.card
end

local function cardRules(card)
    local n = 0
    for _, r in ipairs({ card:GetRegions() }) do
        if r:GetObjectType() == "Texture" and r:IsShown() and r:GetDrawLayer() == "ARTWORK" and not r.__vertex == false then
            n = n + 1
        end
    end
    return n
end

T.test("quests review2 6: the card's accessor lost after dressing gives the held shell back", function()
    local _, ns, qns = Q.load({ version = "3.4" })
    Q.settle()
    Q.set(ns, "enabled", true)
    local card = openCard(qns)
    local shell = DaylightUI.Style.GetShell(card)
    T.eq(shell:IsShown(), false, "fixture: dressed, the shell held hidden")
    T.truthy(ns.Windows.Body(card):IsShown(), "fixture: PinnoUI's body")
    local rules = cardRules(card)
    local get = DaylightUI.Style.GetShell
    DaylightUI.Style.GetShell = nil
    openCard(qns)
    card = openCard(qns)
    T.truthy(card:IsShown(), "fixture: the card shown again")
    T.eq(shell:IsShown(), true, "Daylight UI's shell given back")
    T.falsy(ns.Windows.Body(card):IsShown(), "no PinnoUI body")
    T.truthy(cardRules(card) < rules or rules == 0, "no PinnoUI rules")
    Q.set(ns, "trackerBodyAlpha", 0.6)
    T.eq(shell:IsShown(), true, "a card setting leaves the shell shown")
    T.falsy(ns.Windows.Body(card):IsShown(), "and draws no body")
    T.eq(ns.Windows.Pending(), 0)
    DaylightUI.Style.GetShell = get
    R.noErrors()
end)

T.test("quests review2 6: a shell whose Hide refuses keeps it, with no body over it, until a try hides it", function()
    local _, ns, qns = Q.load({ version = "3.4" })
    Q.settle()
    local card = openCard(qns)
    local shell = DaylightUI.Style.GetShell(card)
    T.eq(shell:IsShown(), true, "fixture: the card open in its shell")
    local refusing, refused = true, 0
    shell.Hide = function(self)
        if refusing and fromWindows() then
            refused = refused + 1
            error("refused")
        end
        return getmetatable(self).__index(self, "Hide")(self)
    end
    Q.set(ns, "enabled", true)
    T.truthy(refused > 0, "fixture: refused")
    local b = ns.Windows.Body(card)
    T.eq(shell:IsShown(), true, "the shell kept while it refuses")
    T.falsy(b and b:IsShown(), "no PinnoUI body over it")
    refusing = false
    stub.FireEvent("PLAYER_EQUIPMENT_CHANGED")
    Q.settle()
    T.eq(shell:IsShown(), false, "tried again: hidden")
    T.truthy(ns.Windows.Body(card):IsShown(), "and PinnoUI's body over it")
    T.eq(ns.Windows.Pending(), 0)
    wipe(stub.errors)
end)

-- == 7. Failures inside a guarded call reach the tries ==

T.test("quests review2 7: a header rule's color refused once inside a tracker paint is painted again", function()
    local _, ns, qns = Q.load({ version = "3.4" })
    Q.settle()
    Q.set(ns, "enabled", true)
    Q.set(ns, "trackerRuleAlpha", 0.75)
    local h = Q.header(qns.Tracker)
    T.near(Q.vc(h.rule)[4], 0.75, 1e-6, "fixture: 75%")
    local refused = 0
    h.rule.SetVertexColor = function(self, ...)
        if refused == 0 and debug.getinfo(2, "S").source:find("PinnoUI[/\\]Look[/\\]Render%.lua") then
            refused = 1
            error("refused")
        end
        return getmetatable(self).__index(self, "SetVertexColor")(self, ...)
    end
    qns.Tracker.Queue(false)
    Q.settle()
    T.eq(refused, 1, "fixture: refused once")
    T.near(Q.vc(h.rule)[4], 0.75, 1e-6, "painted again: 75%")
    T.eq(ns.Windows.Pending(), 0)
    wipe(stub.errors)
end)

T.test("quests review2 7: a background give-back refused once while the page changes is tried again", function()
    local _, ns, qns = Q.load({ version = "3.4" })
    local f = Q.open(qns)
    Q.set(ns, "detailsOn", false)
    Q.set(ns, "enabled", true)
    T.eq(f.bg:IsShown(), false, "fixture: the list dressed")
    local refused = 0
    f.bg.SetShown = function(self, v)
        if refused == 0 and fromWindows() then
            refused = 1
            error("refused")
        end
        return getmetatable(self).__index(self, "SetShown")(self, v)
    end
    qns.Journal.ShowQuest(3)
    Q.settle()
    T.eq(refused, 1, "fixture: refused once")
    T.eq(f.bg:IsShown(), true, "Daylight UI's background on the quest page")
    T.eq(ns.Windows.Pending(), 0)
    wipe(stub.errors)
end)

-- == 8. Availability on every quest route ==

local function noneLeft(DUI, ns, f, what)
    T.isnil(next(ns.Windows.QuestHooks()), what .. ": no quest hook")
    T.isnil(next(ns.Windows.QuestPaints()), what .. ": no quest paint")
    T.falsy(DUI.APIReport.Painting("questrow"), what .. ": the row paint stopped")
    T.eq(f.bg:IsShown(), true, what .. ": Daylight UI's background")
    T.eq(ns.Windows.Pending(), 0)
end

T.test("quests review2 8: a details layer change with Details.Show missing ends every quest hook and paint", function()
    local DUI, ns, qns = Q.load({ version = "3.4" })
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
    qns.Journal.ShowQuest(3)
    Q.settle()
    qns.Details.Show = nil
    R.set(ns, "bodyAlpha", 0.5)
    noneLeft(DUI, ns, f, "details layer")
    wipe(stub.errors)
end)

T.test("quests review2 8: a footer hover with Details.Show missing ends every quest hook and paint", function()
    local DUI, ns, qns = Q.load({ version = "3.4" })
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
    qns.Journal.ShowQuest(3)
    Q.settle()
    qns.Details.Show = nil
    local b = f.quest.footer.buttons[2]
    b:GetScript("OnEnter")(b)
    stub.RunTimers()
    noneLeft(DUI, ns, f, "footer hover")
    wipe(stub.errors)
end)

T.test("quests review2 8: without Motion.Tween the row washes are Daylight UI's", function()
    local _, ns, qns = Q.load({ version = "3.4" })
    local f = Q.open(qns)
    Q.set(ns, "enabled", true)
    local row = Q.row(f, 3)
    row:GetScript("OnEnter")(row)
    Q.settle()
    local s = ns.Windows.StandIn(row.hi)
    T.truthy(s and s:IsShown(), "fixture: PinnoUI's wash")
    local tween = DaylightUI.Motion.Tween
    DaylightUI.Motion.Tween = nil
    R.set(ns, "hoverAlpha", 0.2)
    T.eq(row.hi:IsShown(), true, "Daylight UI's wash shows")
    T.falsy(s:IsShown(), "PinnoUI's wash gone")
    T.eq(ns.Windows.Pending(), 0)
    DaylightUI.Motion.Tween = tween
    R.noErrors()
end)

-- == 9. The native runs' accounting ==

T.test("quests review2 9: a native load counts as dressed only with every quest hook hearing, qlight included", function()
    local N = require("quests_native")
    local DUI, ns = Q.load({ version = "3.4" })
    Q.settle()
    -- The NPC window's routes share qlight and the tile paint (docs/tasks/p3-parts-npc.yaml): its
    -- switch is off here, so the quest routes stand alone.

    Q.set(ns, "npcOn", false)
    Q.set(ns, "enabled", true)
    T.truthy(N.allDressed(DUI, ns), "fixture: every hook and paint")
    local names = {}
    for name in pairs(ns.Windows.QuestHooks()) do names[#names + 1] = name end
    T.eq(#names, 8, "eight quest hooks")
    for _, name in ipairs(names) do
        local _, ns2 = Q.load({ version = "3.4" })
        Q.settle()
        Q.set(ns2, "npcOn", false)
        Q.set(ns2, "enabled", true)
        ns2.Daylight.Windows.Unhook(ns2.Windows.QuestHooks()[name])
        T.falsy(N.allDressed(DaylightUI, ns2), name .. " unhooked: not dressed")
    end
    R.noErrors()
end)
