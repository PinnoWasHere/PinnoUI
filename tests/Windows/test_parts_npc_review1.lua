local stub = require("stub")
local R = require("reach")
local NW = require("npcworld")
local QW = require("questworld")
local Q = require("quests_world")

-- Codex review 1 of the window part builders (docs/tasks/p3-parts-npc.yaml, fix1): a switch turned
-- off and on, a tile reused for a reward with no item, a hover left behind by a hidden tile, the
-- physical px of a journal whose scale changed, the washes given back, and the page dressed.

local function frame(n)
    for _ = 1, n or 1 do
        stub.RunTimers()
        DaylightUI.Win.Followers.Tick()
        local d = DaylightUI.Win.Feel.Driver()
        if d then stub.RunOnUpdate(d, 1 / 30) end
        local m = DaylightUI.Motion.Driver()
        if m then stub.RunOnUpdate(m, 1 / 30) end
    end
end

local function isTile(p) return p.bg ~= nil and p.pick ~= nil and p.well ~= nil end

local function tiles(stack)
    local out = {}
    for _, p in ipairs(stack.pieces) do if p:IsShown() and isTile(p) then out[#out + 1] = p end end
    return out
end

local function talk() return DaylightUINpc.pages.talk end

local function reward(q)
    NW.Quest("COMPLETE", q or NW.Candles())
    frame(30)
    return tiles(talk().stack)
end

-- PinnoUI's textures on tile b at a draw layer and sublevel, in the order they were made. A
-- border's four are its top, bottom, left and right strips.
local function layer(b, name, sub)
    local out = {}
    for _, t in ipairs({ b:GetRegions() }) do
        if t:GetObjectType() == "Texture" and t ~= b.bg and t ~= b.pick then
            local l, s = t:GetDrawLayer()
            if l == name and s == sub then out[#out + 1] = t end
        end
    end
    return out
end

local function tint(b) return layer(b, "BACKGROUND", 2)[1] end
local function border(b) return layer(b, "BACKGROUND", 1) end
local function ring(b) return layer(b, "BORDER", 1) end

local function anyShown(list)
    for _, t in ipairs(list) do if t:IsShown() then return true end end
    return false
end

-- The rarity outline on tile b: its shown strips anchored round the icon from outside it.
local function rarity(b)
    local out = {}
    for _, t in ipairs({ b:GetRegions() }) do
        if t:GetObjectType() == "Texture" and t:IsShown() and t:GetNumPoints() == 2 then
            local p, rel, _, x, y = t:GetPoint(1)
            if rel == b.icon and p == "TOPLEFT" and (x or 0) < 0 and (y or 0) > 0 then out[#out + 1] = { t, y } end
        end
    end
    return out[1]
end

-- n physical px in region r's units, from the screen's height alone (768 units at scale 1).
local function px(r, n)
    local _, h = GetPhysicalScreenSize()
    return n * 768 / h / r:GetEffectiveScale()
end

-- How deep a border's top strip reaches into its region.
local function depth(list)
    local p, _, relP, _, y = list[1]:GetPoint(2)
    T.eq(p, "BOTTOMRIGHT")
    T.eq(relP, "TOPRIGHT")
    return -y
end

-- The NPC window and the journal in one world.
local function loadBoth()
    local quests = QW.world({ quests = Q.QUESTS, zone = "Elwynn Forest", map = true })
    local npc = NW.world({})
    local DUI, ns = stub.LoadPlugin({ module = true, quests = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        npc()
        quests()
    end })
    stub.RunTimers()
    return DUI, ns, stub.quests
end

local function ringed(b, what)
    T.eq(b.edge:IsShown(), false, what .. ": Daylight UI's ring hidden")
    T.truthy(rarity(b), what .. ": PinnoUI's rarity ring")
end

local function bare(b, what)
    T.eq(b.edge:IsShown(), true, what .. ": Daylight UI's ring")
    T.falsy(rarity(b), what .. ": no rarity ring of PinnoUI's")
end

-- == 1. Paint records outlive a switch ==

T.test("parts review1 1: the quest details off and on with the NPC window on: the reward rings come back", function()
    local DUI, ns, qns = loadBoth()
    local f = Q.open(qns)
    qns.Journal.ShowQuest(1)
    Q.settle()
    Q.set(ns, "enabled", true)
    local ts = tiles(f.quest.stack)
    T.truthy(#ts >= 2, "fixture: reward tiles")
    for _, b in ipairs(ts) do ringed(b, "on") end
    Q.set(ns, "detailsOn", false)
    T.truthy(DUI.APIReport.Painting("questitem"), "fixture: the paint still serves the NPC window")
    for _, b in ipairs(ts) do bare(b, "off") end
    Q.set(ns, "detailsOn", true)
    for _, b in ipairs(ts) do ringed(b, "on again") end

    -- Filled while the switch is off, then on.

    Q.set(ns, "detailsOn", false)
    qns.Journal.FillQuest(false)
    for _, b in ipairs(tiles(f.quest.stack)) do bare(b, "refilled off") end
    Q.set(ns, "detailsOn", true)
    for _, b in ipairs(tiles(f.quest.stack)) do ringed(b, "refilled off, then on") end
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("parts review1 1: the NPC window off and on with the quest details on: the reward rings come back", function()
    local DUI, ns = loadBoth()
    R.set(ns, "enabled", true)
    local ts = reward()
    T.eq(#ts, 3, "fixture: three choices")
    for _, b in ipairs(ts) do ringed(b, "on") end
    R.set(ns, "npcOn", false)
    T.truthy(DUI.APIReport.Painting("questitem"), "fixture: the paint still serves the quest details")
    for _, b in ipairs(ts) do bare(b, "off") end
    R.set(ns, "npcOn", true)
    for _, b in ipairs(ts) do ringed(b, "on again") end
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

-- == 2. A tile reused for a reward with no item ==

local function spellReward()
    local q = NW.Candles()
    q.choices, q.rewards = {}, {}
    q.spells = { { spellID = 133, name = "Fireball", texture = 1 } }
    return q
end

T.test("parts review1 2: a tile reused for a spell takes no rarity ring of the item it held", function()
    local _, ns = R.load(NW.world({}))
    R.set(ns, "enabled", true)
    local was = reward()[1]
    ringed(was, "the item")
    local ts = reward(spellReward())
    T.eq(#ts, 1, "fixture: one spell tile")
    T.eq(ts[1], was, "fixture: the first tile, reused")
    T.isnil(ts[1].spec.questItem, "fixture: no item on it")
    bare(ts[1], "the spell")
    R.set(ns, "rarityAlpha", 0.5)
    bare(ts[1], "the spell, after a look change")

    -- The switch off while the tile changed: nothing of the item comes back with it.

    ringed(reward()[1], "the item again")
    R.set(ns, "npcOn", false)
    reward(spellReward())
    R.set(ns, "npcOn", true)
    bare(was, "the spell filled while off, then on")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

-- == 3. A hover left behind ==

T.test("parts review1 3: a tile hidden under the pointer and shown again away from it has no hover", function()
    local _, ns = R.load(NW.world({}))
    R.set(ns, "enabled", true)
    local b = reward()[1]
    stub.MouseEnter(b)
    T.truthy(tint(b):IsShown(), "fixture: hot under the pointer")

    -- The pointer still on it: a refill keeps the hover.

    stub.npc.Window.Refill()
    frame()
    T.truthy(tint(b):IsShown(), "still under the pointer after a refill")

    -- Hidden with no OnLeave, then shown with the pointer elsewhere.

    b.__over = nil
    NW.Quest("PROGRESS", NW.Candles())
    frame(30)
    b = reward()[1]
    T.near(R.vc(b.bg)[4], 0.07, 1e-6, "fixture: Daylight UI's own lit write is still on the tile")
    T.falsy(tint(b):IsShown(), "no hover tint")

    -- The tile is laid out after it was dressed: the pointer is on it by the next frame.

    b.__over = true
    stub.npc.Window.Refill()
    b.__over = nil
    frame()
    T.falsy(tint(b):IsShown(), "the hover is read again on the next frame")
    stub.MouseEnter(b)
    T.truthy(tint(b):IsShown(), "a real hover lights it")
    stub.MouseLeave(b)
    T.falsy(tint(b):IsShown(), "and goes with the pointer")
    if GameTooltip then GameTooltip:Hide() end
    R.noErrors()
end)

-- == 4. The journal's scale ==

T.test("parts review1 4: the map resized: every piece on the quest page keeps its physical px", function()
    local _, ns, qns = Q.load()
    local f = Q.open(qns)
    qns.Journal.ShowQuest(1)
    Q.settle()
    Q.set(ns, "enabled", true)
    Q.set(ns, "buttonEdgeSize", 3)
    Q.set(ns, "raritySize", 2)
    Q.set(ns, "sectionSize", 2)
    local ts = tiles(f.quest.stack)
    local sec
    for _, p in ipairs(f.quest.stack.pieces) do if p.isSection and p:IsShown() then sec = sec or p end end
    T.truthy(sec, "fixture: a section")
    local function sizes(what)
        for _, b in ipairs(ts) do
            T.near(depth(border(b)), px(b, 3), 1e-6, what .. ": tile border 3 px")
            T.near(rarity(b)[2], px(b, 2), 1e-6, what .. ": rarity ring 2 px")
        end
        T.near(ns.Windows.Overlay(sec.line):GetHeight(), px(sec, 2), 1e-6, what .. ": section rule 2 px")
    end
    sizes("as opened")
    local before = f:GetEffectiveScale()
    qns.Journal.holder:SetScale(qns.Journal.holder:GetScale() * 0.5)
    Q.settle(2)
    T.near(f:GetEffectiveScale(), before * 0.5, 1e-6, "fixture: the journal at half its scale")
    sizes("at half scale")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

-- == 5. Washes ==

T.test("parts review1 5: only a picked tile's wash is recolored; the others keep Daylight UI's paint", function()
    local _, ns = R.load(NW.world({}))
    local ts = reward()
    local native = {}
    for i, b in ipairs(ts) do native[i] = R.vc(b.pick) end
    T.near(native[1][4], DaylightUI.Win.Parts.PICKED[4], 1e-6, "fixture: Daylight UI's own unpicked paint")
    R.set(ns, "enabled", true)
    local function same(i, what)
        local now = R.vc(ts[i].pick)
        R.near(now, native[i], what .. ": wash " .. i .. " color")
        T.near(now[4], native[i][4], 1e-6, what .. ": wash " .. i .. " opacity")
    end
    for i = 1, 3 do same(i, "dressed") end
    stub.npc.Window.Pick(2)
    T.near(R.vc(ts[2].pick)[4], 0.21, 1e-6, "the picked wash at 21%")
    same(1, "a pick")
    same(3, "a pick")
    stub.npc.Window.Pick(3)
    T.near(R.vc(ts[2].pick)[4], 0.16, 1e-6, "the wash picked before is Daylight UI's paint of a pick")
    T.falsy(anyShown(ring(ts[2])), "with no edge")
    R.set(ns, "npcOn", false)
    same(1, "off")
    T.near(R.vc(ts[2].pick)[4], 0.16, 1e-6, "off: the earlier pick's paint")
    T.near(R.vc(ts[3].pick)[4], 0.16, 1e-6, "off: the pick's paint")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

-- == 6. The open page alone ==

T.test("parts review1 6: with the scene open the window's hidden page is not dressed, and back", function()
    local _, ns = R.load(NW.world({}))
    R.set(ns, "enabled", true)
    local N = stub.npc.Window
    reward()
    local db = DaylightUI:GetModule("NPC").db
    db.look = "immersive"
    NW.Quest("COMPLETE", NW.Candles())
    frame(60)
    T.eq(N.open, DaylightUINpcScene, "fixture: the scene is open")
    T.truthy(talk():IsShown(), "fixture: the window's page is still shown under its hidden window")
    local scene = tiles(DaylightUINpcScene.pages.talk.stack)
    T.eq(scene[1].bg:IsShown(), false, "the scene's opening fill is dressed")

    -- What the hidden page's border reads now stays through a pick and a look change.

    local hidden = border(tiles(talk().stack)[1])[1]
    local writes = 0
    hooksecurefunc(hidden, "SetVertexColor", function() writes = writes + 1 end)
    N.Pick(1)
    N.Refill()
    R.set(ns, "strokeAlpha", 0.5)
    T.eq(writes, 0, "the hidden page is left alone")
    T.near(R.vc(border(tiles(DaylightUINpcScene.pages.talk.stack)[2])[1])[4], 0.5, 1e-6, "the scene takes the look")

    -- Back to the window: its opening fill takes the look it missed.

    db.look = "window"
    NW.Quest("COMPLETE", NW.Candles())
    frame(60)
    T.eq(N.open, DaylightUINpc, "fixture: the window is open")
    T.near(R.vc(border(tiles(talk().stack)[1])[1])[4], 0.5, 1e-6, "the window's page takes the look as it opens")
    R.noErrors()
end)

-- == Review 2 ==

T.test("parts review2 4: controller mode with the World map look off: a resize or reset lays the reward borders and rings again", function()
    local M = require("map_world")
    local DUI, ns, qns = M.load()
    M.pad(true)
    R.set(ns, "enabled", true)
    R.set(ns, "mapOn", false)
    Q.set(ns, "buttonEdgeSize", 3)
    Q.set(ns, "raritySize", 2)
    local MM = stub.skins.MapMove
    DaylightUI:GetModule("Skins").db.mapScale = 0.6
    DaylightUI:GetModule("Skins").db.mapSpot = { 100, 700 }
    local f = M.open(qns)
    qns.Journal.ShowQuest(1)
    Q.settle()
    M.padSpot(qns, f)
    local ts = tiles(f.quest.stack)
    T.truthy(#ts >= 2, "fixture: reward tiles")
    local function sizes(what)
        for _, b in ipairs(ts) do
            T.near(depth(border(b)), px(b, 3), 1e-6, what .. ": tile border 3 px")
            T.near(rarity(b)[2], px(b, 2), 1e-6, what .. ": rarity ring 2 px")
        end
    end
    sizes("as opened")

    local before = f:GetEffectiveScale()
    local grip = MM.grip
    stub.cursorPos = { 1100, 250 }
    grip:GetScript("OnMouseDown")(grip, "LeftButton")
    for i = 1, 5 do
        stub.cursorPos = { 1100 + 30 * i, 250 - 20 * i }
        MM.SizeStep()
    end
    stub.FireEvent("GLOBAL_MOUSE_UP", "LeftButton")
    grip:GetScript("OnMouseUp")(grip, "LeftButton")
    qns.Journal.Follow()                            -- Daylight UI's own next frame
    Q.settle()
    T.truthy(math.abs(f:GetEffectiveScale() - before) > 0.01, "fixture: the grip scaled the map")
    sizes("the grip released")

    before = f:GetEffectiveScale()
    stub.FireEvent("GLOBAL_MOUSE_UP", "RightButton")
    MM.bar:GetScript("OnMouseUp")(MM.bar, "RightButton")
    qns.Journal.Follow()
    T.truthy(math.abs(f:GetEffectiveScale() - before) > 0.01, "fixture: the reset scaled the map")
    Q.settle()
    sizes("after the reset")
    T.eq(ns.Windows.Pending(), 0)
    M.pad(false)
    R.noErrors()
end)

T.test("parts review2 7: an item from the game leaves a given back tile alone", function()
    local _, ns = loadBoth()
    R.set(ns, "enabled", true)
    local b = reward()[1]
    local strip = rarity(b)[1]
    R.set(ns, "npcOn", false)
    bare(b, "off")
    local hides = 0
    hooksecurefunc(strip, "Hide", function() hides = hides + 1 end)

    -- The event alone: Daylight UI's own refill comes on a timer and paints the tile again.

    stub.FireEvent("GET_ITEM_INFO_RECEIVED", 999999)
    T.eq(hides, 0, "nothing of the tile's is written")
    bare(b, "after the item")
    R.noErrors()
end)
