local stub = require("stub")
local R = require("reach")
local NW = require("npcworld")
require("former_look").Use()

-- The NPC window's talk pages and scene (Study 043-D B, 043-E reuse) and the journal's reward
-- tiles (docs/tasks/p3-parts-npc.yaml): section rules, reward tiles' housing, selection, hover,
-- rarity edges, the footer rule and its buttons, behind the NPC window's own switch.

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

local function loadNpc() return R.load(NW.world({})) end

-- The fake game lays nothing out, so a region says where its one TOPLEFT anchor puts it (as
-- Daylight UI's own pick tests do), and Parts.PickWash can measure where a wash travels from.
local function laidOut(f)
    f.GetTop = function(self)
        local p, _, _, _, y = self:GetPoint(1)
        return p == "TOPLEFT" and y or 0
    end
    f.GetBottom = function(self) return self:GetTop() - (self:GetHeight() or 0) end
    f.GetLeft = function(self)
        local p, _, _, x = self:GetPoint(1)
        return p == "TOPLEFT" and x or 0
    end
    f.GetRight = function(self) return self:GetLeft() + (self:GetWidth() or 0) end
end

local GOSSIP = { text = "Welcome to the inn.", options = { { name = "Make this inn your home.", icon = 1 },
    { name = "Let me browse your goods.", icon = 2 } },
    available = { { title = "Kobold Candles", questLevel = 6, questID = 60 } }, active = {} }

local function talk() return DaylightUINpc.pages.talk end

local function pieces(page, test)
    local out = {}
    for _, p in ipairs(page.stack.pieces) do
        if p:IsShown() and test(p) then out[#out + 1] = p end
    end
    return out
end

local function isTile(p) return p.bg ~= nil and p.pick ~= nil and p.well ~= nil end
local function tiles(page) return pieces(page, isTile) end
local function sections(page) return pieces(page, function(p) return p.isSection == true end) end
local function rows(page) return pieces(page, function(p) return p.hi ~= nil and type(p.Lit) == "function" end) end

local function values(ns)
    local class = select(2, UnitClass("player"))
    return ns.Style.WindowValues(function(k) return ns.Get("windows." .. k) end, class)
end

local function turnIn()
    NW.Quest("COMPLETE", NW.Candles())
    frame(30)
    return DaylightUINpc
end

-- PinnoUI's textures on region r at draw layer and sublevel, shown.
local function own(r, layer, sub)
    local out = {}
    for _, t in ipairs({ r:GetRegions() }) do
        if t:GetObjectType() == "Texture" and t:IsShown() then
            local l, s = t:GetDrawLayer()
            if l == layer and (sub == nil or s == sub) then out[#out + 1] = t end
        end
    end
    return out
end

-- The housing PinnoUI drew on tile b: { well, tint, edges, ring } read back from its layers.
local function housing(b)
    local h = { edges = {}, ring = {} }
    for _, t in ipairs({ b:GetRegions() }) do
        if t:GetObjectType() == "Texture" and t ~= b.bg and t ~= b.pick then
            local l, s = t:GetDrawLayer()
            if l == "BACKGROUND" and s == 0 then h.well = t
            elseif l == "BACKGROUND" and s == 2 then h.tint = t
            elseif l == "BACKGROUND" and s == 1 then h.edges[#h.edges + 1] = t
            elseif l == "BORDER" and s == 1 then h.ring[#h.ring + 1] = t end
        end
    end
    return h
end

-- A border's strips e (top, bottom, left, right, as they were made) lie inside region r, n physical
-- px deep: n px in r's units, worked out from the screen's height alone (768 units at scale 1).
local function deep(e, r, n, what)
    local _, h = GetPhysicalScreenSize()
    local d = n * 768 / h / r:GetEffectiveScale()
    local want = {
        { "TOPLEFT", "TOPLEFT", 0, 0, "BOTTOMRIGHT", "TOPRIGHT", 0, -d },
        { "TOPLEFT", "BOTTOMLEFT", 0, d, "BOTTOMRIGHT", "BOTTOMRIGHT", 0, 0 },
        { "TOPLEFT", "TOPLEFT", 0, -d, "BOTTOMRIGHT", "BOTTOMLEFT", d, d },
        { "TOPLEFT", "TOPRIGHT", -d, -d, "BOTTOMRIGHT", "BOTTOMRIGHT", 0, d },
    }
    T.eq(#e, 4, what .. ": four strips")
    for i, w in ipairs(want) do
        T.eq(e[i]:GetNumPoints(), 2, what .. ": strip " .. i)
        for k = 1, 2 do
            local at = (k - 1) * 4
            local p, rel, relP, x, y = e[i]:GetPoint(k)
            T.eq(p, w[at + 1], what .. ": strip " .. i .. " point")
            T.eq(rel, r, what .. ": strip " .. i .. " region")
            T.eq(relP, w[at + 2], what .. ": strip " .. i .. " relative point")
            T.near(x or 0, w[at + 3], 1e-6, what .. ": strip " .. i .. " x")
            T.near(y or 0, w[at + 4], 1e-6, what .. ": strip " .. i .. " y")
        end
    end
end

local function anyShown(list)
    for _, t in ipairs(list) do if t:IsShown() then return true end end
    return false
end

-- PinnoUI's housing on a footer button.
local function buttonHousing(b)
    for _, c in ipairs({ b:GetChildren() }) do
        if rawget(c, "tint") then return c end
    end
end

-- == The layers ==

T.test("parts npc: the talk page's layers are the shared look's", function()
    local _, ns = loadNpc()
    local d = ns.DEFAULTS.windows
    T.near(d.sectionAlpha, 0.40, 1e-9); T.eq(d.sectionSize, 1)
    T.near(d.tileAlpha, 0.10, 1e-9); R.near(d.tileColor, ns.Style.Hex("77757a"), "tile #77757a")
    T.near(d.tileEdgeAlpha, 0.18, 1e-9); T.eq(d.buttonEdgeSize, 1); T.eq(d.tileEdgeSource, "class")
    T.near(d.hoverAlpha, 0.12, 1e-9)
    T.near(d.washAlpha, 0.21, 1e-9); T.eq(d.washSize, 3)
    T.near(d.rarityAlpha, 1, 1e-9); T.eq(d.raritySize, 2)
    T.near(d.buttonAlpha, 0.85, 1e-9); T.near(d.buttonEdgeAlpha, 0.45, 1e-9)
    T.near(d.litAlpha, 1, 1e-9)
    T.eq(d.buttonPrimarySource, "class", "primary top edge in the class color")
    T.near(d.footerAlpha, 0.30, 1e-9); T.eq(d.sectionSize, 1)
    R.noErrors()
end)

-- == The reward page ==

T.test("parts npc: the reward page wears 043-D: sections, tiles, rarity, footer rule and buttons", function()
    local DUI, ns = loadNpc()
    R.set(ns, "enabled", true)
    local f = turnIn()
    local page = talk()
    local v = values(ns, "npc")
    local accent = R.classColor(ns)
    T.truthy(ns.Windows.QuestHooks().npage, "the talk page hook")

    local secs = sections(page)
    T.truthy(#secs > 0, "fixture: a section")
    for _, s in ipairs(secs) do
        T.eq(s.line:IsShown(), false, "Daylight UI's section line hidden")
        local o = ns.Windows.Overlay(s.line)
        T.truthy(o and o:IsShown(), "PinnoUI's section rule")
        R.near(R.vc(o), accent, "section rule in the class color")
        T.near(R.vc(o)[4], 0.40, 1e-6, "section rule 40%")
        T.near(o:GetHeight(), ns.Geometry.Px(s, 1), 1e-6, "section rule 1 px")
    end

    local ts = tiles(page)
    T.eq(#ts, 3, "fixture: three reward choices")
    for _, b in ipairs(ts) do
        T.eq(b.bg:IsShown(), false, "Daylight UI's tile background hidden")
        local h = housing(b)
        T.truthy(h.well and h.well:IsShown(), "the tile fill")
        R.near(R.vc(h.well), ns.Style.Hex("77757a"), "tile fill #77757a")
        T.near(R.vc(h.well)[4], 0.10, 1e-6, "tile fill 10%")
        T.eq(#h.edges, 4, "four border strips")
        for _, e in ipairs(h.edges) do
            T.truthy(e:IsShown(), "tile border shows")
            R.near(R.vc(e), accent, "tile border in the class color")
            T.near(R.vc(e)[4], 0.18, 1e-6, "tile border 18%")
        end
        T.falsy(h.tint:IsShown(), "no hover tint without the pointer")
        T.falsy(anyShown(h.ring), "no selected edge: nothing picked yet")
        T.eq(b.edge:IsShown(), false, "Daylight UI's quality ring hidden")
    end
    T.truthy(DUI.APIReport.Painting("questitem"), "the tile paint")

    local foot = page.foot
    T.eq(foot.frame.line:IsShown(), false, "Daylight UI's footer line hidden")
    local fr = ns.Windows.Overlay(foot.frame.line)
    T.truthy(fr and fr:IsShown(), "PinnoUI's footer rule")
    T.near(R.vc(fr)[4], 0.30, 1e-6, "footer rule 30%")
    local shown = 0
    for _, b in ipairs(foot.buttons) do
        if b:IsShown() then
            shown = shown + 1
            local o = buttonHousing(b)
            T.truthy(o and o:IsShown(), "a button housing")
            local k = b:IsEnabled() and 1 or 0.42
            T.near(R.vc(o.well)[4], 0.85 * k, 1e-6, "button background 85%")
            T.eq(b.outline:IsShown(), false, "Daylight UI's outline hidden")
            local main = rawget(b, "main") == true
            local top = R.vc(o.edges.top)
            if main then
                R.near(top, ns.Style.WindowPigment(), "the primary action's top edge")
            else
                R.near(top, accent, "a button's top edge in the class color")
                T.near(top[4], 0.45 * k, 1e-6, "button border 45%")
            end
        end
    end
    T.eq(shown, 2, "fixture: Complete and Later")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("parts npc: a pick then another: the wash travels on Daylight UI's own wash, the edge rides it", function()
    local _, ns = loadNpc()
    R.set(ns, "enabled", true)
    turnIn()
    local page = talk()
    local ts = tiles(page)
    laidOut(page.stack.child)
    for _, t in ipairs(ts) do laidOut(t) end
    local N = stub.npc.Window
    local accent = R.classColor(ns)
    N.Pick(1)
    frame(30)
    local a, b = ts[1], ts[2]
    T.eq(a.picked, true, "Daylight UI picked the first")
    T.eq(a.pick:IsShown(), true, "Daylight UI's wash shows on the first")
    R.near(R.vc(a.pick), accent, "the wash in the class color")
    T.near(R.vc(a.pick)[4], 0.21, 1e-6, "wash 21%")
    local h = housing(a)
    T.eq(#h.ring, 4, "four edge strips")
    for _, e in ipairs(h.ring) do
        T.truthy(e:IsShown(), "the selected edge shows")
        T.near(R.vc(e)[4], 1, 1e-6, "selected edge 100%")
        local _, rel = e:GetPoint(1)
        T.eq(rel, a.pick, "the edge is anchored to the wash")
    end
    deep(h.ring, a.pick, 3, "selected edge 3 px")
    T.falsy(h.well:IsShown(), "a picked tile shows its wash alone")
    T.falsy(anyShown(h.edges), "and no tile border")

    N.Pick(2)
    T.eq(b.pick:IsShown(), true, "the wash on the second")
    T.eq(a.pick:IsShown(), false, "off the first")
    local _, _, _, x = b.pick:GetPoint(1)
    T.truthy(type(x) == "number" and x < 0, "Daylight UI's wash travels from the first, on its left")
    local hb = housing(b)
    for _, e in ipairs(hb.ring) do
        T.truthy(e:IsShown(), "the edge shows on the second while it travels")
        local _, rel = e:GetPoint(1)
        T.eq(rel, b.pick, "riding the second's wash")
    end
    T.falsy(anyShown(housing(a).ring), "the first's edge goes with its wash")
    T.truthy(housing(a).well:IsShown(), "the first is a plain tile again")
    frame(30)
    T.near(R.vc(b.pick)[4], 0.21, 1e-6, "wash 21% on landing")

    -- Complete sends the picked reward once.

    T.eq(N.OnKey("SPACE"), true)
    T.deq(NW.Calls("GetQuestReward"), { { 2 } }, "the turn-in sent the picked reward, once")
    R.noErrors()
end)

T.test("parts npc: a tile's hover is read from Daylight UI's own writes; no script of PinnoUI's on a tile", function()
    local _, ns = loadNpc()
    local f = turnIn()
    local b = tiles(talk())[3]
    local enter, leave = b:GetScript("OnEnter"), b:GetScript("OnLeave")
    R.set(ns, "enabled", true)
    T.eq(b:GetScript("OnEnter"), enter, "Daylight UI's OnEnter stays its own")
    T.eq(b:GetScript("OnLeave"), leave)
    local h = housing(b)
    enter(b)
    T.truthy(h.tint:IsShown(), "the hover tint")
    R.near(R.vc(h.tint), R.classColor(ns), "hover in the class color")
    T.near(R.vc(h.tint)[4], 0.12, 1e-6, "hover 12%")
    T.eq(b.bg:IsShown(), false, "Daylight UI's background stays hidden")
    leave(b)
    T.falsy(h.tint:IsShown(), "the hover goes with the pointer")
    if GameTooltip then GameTooltip:Hide() end
    R.noErrors()
end)

T.test("parts npc: each layer's opacity runs 0 to 100 and its color is the player's", function()
    local _, ns = loadNpc()
    R.set(ns, "enabled", true)
    turnIn()
    local page = talk()
    local b = tiles(page)[1]
    local h = housing(b)
    R.set(ns, "tileAlpha", 0)
    T.falsy(h.well:IsShown(), "tile fill at 0")
    R.set(ns, "tileAlpha", 1)
    T.near(R.vc(h.well)[4], 1, 1e-6, "tile fill at 100")
    R.set(ns, "tileColor", { 1, 0, 0 })
    R.near(R.vc(h.well), { 1, 0, 0 }, "a tile color of the player's")
    R.set(ns, "buttonEdgeSize", 0)
    T.falsy(anyShown(h.edges), "tile border at size 0")
    R.set(ns, "buttonEdgeSize", 3)
    T.truthy(anyShown(h.edges))
    deep(h.edges, b, 3, "tile border 3 px")
    R.set(ns, "tileEdgeSource", "custom")
    R.set(ns, "tileEdgeColor", { 0, 1, 0 })
    R.near(R.vc(h.edges[1]), { 0, 1, 0 }, "a custom tile border")
    local s = sections(page)[1]
    R.set(ns, "sectionAlpha", 0)
    T.falsy(ns.Windows.Overlay(s.line):IsShown(), "section rule at 0")
    R.set(ns, "sectionAlpha", 1)
    T.near(R.vc(ns.Windows.Overlay(s.line))[4], 1, 1e-6, "section rule at 100")
    R.set(ns, "footerAlpha", 0)
    T.falsy(ns.Windows.Overlay(page.foot.frame.line):IsShown(), "footer rule at 0")
    local o = buttonHousing(page.foot.buttons[1])
    R.set(ns, "buttonAlpha", 0)
    T.falsy(o.well:IsShown(), "button background at 0")
    stub.npc.Window.Pick(1)
    R.set(ns, "washAlpha", 1)
    T.near(R.vc(b.pick)[4], 1, 1e-6, "wash at 100")
    R.set(ns, "washAlpha", 0)
    T.near(R.vc(b.pick)[4], 0, 1e-6, "wash at 0")
    R.set(ns, "washSize", 0)
    T.falsy(anyShown(housing(b).ring), "selected edge at 0")
    R.set(ns, "rarityAlpha", 0)
    R.set(ns, "rarityAlpha", 1)
    T.eq(b.edge:IsShown(), false, "Daylight UI's ring stays hidden")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("parts npc: a style change repaints Daylight UI's palette; the window paint dresses the page again", function()
    local _, ns = loadNpc()
    R.set(ns, "enabled", true)
    turnIn()
    local page = talk()
    stub.npc.Window.Pick(1)
    local b = tiles(page)[1]
    T.near(R.vc(b.pick)[4], 0.21, 1e-6, "fixture: the wash at 21%")
    DaylightUI.RepaintStyle()
    stub.RunTimers()
    T.near(R.vc(b.pick)[4], 0.21, 1e-6, "the wash still 21% after the repaint")
    T.eq(b.bg:IsShown(), false, "the tile background still hidden")
    T.truthy(ns.Windows.Overlay(sections(page)[1].line):IsShown(), "the section rule still shows")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

-- With the JIT off, Daylight UI's own refill and pick of the reward page cost 36000 and 17900
-- instructions; dressed, 80000 and 44600 (measured 2026-12-21). A pick dresses the whole page
-- again after the footer's paint, as a fill does. On retail a pick costs 47100 (2026-12-30).
local REFILL_BUDGET, PICK_BUDGET = 88000, os.getenv("PINNOUI_GAME") == "retail" and 48100 or 47000

T.test("parts npc: a talk page fill dresses within its budget", function()
    local _, ns = loadNpc()
    turnIn()
    local N = stub.npc.Window
    -- With the JIT off, so the count hook sees every instruction whatever ran before.
    local function count(fn)
        local n = 0
        if jit then jit.flush(); jit.off() end
        debug.sethook(function() n = n + 1 end, "", 100)
        fn()
        debug.sethook()
        if jit then jit.on() end
        return n * 100
    end
    local fillOff, pickOff = count(function() N.Refill() end), count(function() N.Pick(1) end)
    R.set(ns, "enabled", true)
    local fill, pick = count(function() N.Refill() end), count(function() N.Pick(2) end)
    print(("    reward page refill: %d off, %d dressed; a pick: %d off, %d dressed (Lua instructions)")
        :format(fillOff, fill, pickOff, pick))
    T.truthy(fill <= REFILL_BUDGET, "a refill dressed within " .. REFILL_BUDGET .. ": " .. fill)
    T.truthy(pick <= PICK_BUDGET, "a pick dressed within " .. PICK_BUDGET .. ": " .. pick)
    R.noErrors()
end)

-- == Gossip, accept, progress, the scene ==

T.test("parts npc: gossip rows take the hover wash, accept and progress take the sections and buttons", function()
    local _, ns = loadNpc()
    R.set(ns, "enabled", true)
    NW.Gossip(GOSSIP)
    frame(30)
    local page = talk()
    local rs = rows(page)
    T.truthy(#rs >= 3, "fixture: a quest row and two options")
    local r = rs[1]
    r:GetScript("OnEnter")(r)
    frame(30)
    T.eq(r.hi:IsShown(), false, "Daylight UI's wash held hidden")
    local s = ns.Windows.StandIn(r.hi)
    T.truthy(s and s:IsShown(), "PinnoUI's hover wash")
    R.near(R.vc(s), R.classColor(ns), "in the class color")
    T.near(R.vc(s)[4], 0.12, 1e-6, "hover 12%")
    r:GetScript("OnLeave")(r)
    frame(30)
    T.falsy(s:IsShown(), "the wash eases out")
    T.truthy(#sections(page) > 0, "fixture: the Quests section")
    T.truthy(ns.Windows.Overlay(sections(page)[1].line):IsShown(), "the section rule")
    local o = buttonHousing(page.foot.buttons[1])
    T.truthy(o and o:IsShown(), "Goodbye's housing")

    NW.Quest("DETAIL", NW.Candles())
    frame(30)
    T.truthy(#sections(page) > 0, "fixture: accept page sections")
    for _, sec in ipairs(sections(page)) do T.truthy(ns.Windows.Overlay(sec.line):IsShown(), "accept: rule") end
    local accept = page.foot.buttons[1]
    T.eq(rawget(accept, "main"), true, "fixture: Accept is the primary action")
    R.near(R.vc(buttonHousing(accept).edges.top), ns.Style.WindowPigment(), "accept: the primary top edge")

    NW.Quest("PROGRESS", NW.Candles({ completable = false }))
    frame(30)
    local cont = page.foot.buttons[1]
    T.eq(cont:IsEnabled(), false, "fixture: Continue is off")
    T.near(R.vc(buttonHousing(cont).well)[4], 0.85 * 0.42, 1e-6, "an off button's housing at 42%")
    for _, b in ipairs(tiles(page)) do T.eq(b.bg:IsShown(), false, "progress: a required item's tile dressed") end
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("parts npc: the immersive scene's talk page takes the same parts", function()
    local _, ns = loadNpc()
    local N = stub.npc.Window
    ns.Daylight.Set = ns.Daylight.Set
    DaylightUI:GetModule("NPC").db.look = "immersive"
    R.set(ns, "enabled", true)
    NW.Quest("COMPLETE", NW.Candles())
    frame(60)
    T.eq(N.FrameFor("reward"), DaylightUINpcScene, "fixture: the scene shows the reward")
    local page = DaylightUINpcScene.pages.talk
    local ts = tiles(page)
    T.eq(#ts, 3, "fixture: the scene's tiles")
    for _, b in ipairs(ts) do T.eq(b.bg:IsShown(), false, "scene tile dressed") end
    T.truthy(ns.Windows.Overlay(page.foot.frame.line):IsShown(), "scene footer rule")
    for _, b in ipairs(page.foot.buttons) do
        if b:IsShown() then T.truthy(buttonHousing(b):IsShown(), "scene button housing") end
    end
    N.Pick(2)
    T.truthy(anyShown(housing(ts[2]).ring), "the scene's pick takes the edge")
    T.eq(N.OnKey("SPACE"), true)
    T.deq(NW.Calls("GetQuestReward"), { { 2 } }, "the scene's turn-in sent the pick once")
    R.noErrors()
end)

-- == Give-back ==

T.test("parts npc: the NPC switch off gives every talk part back as found; on dresses them again", function()
    local DUI, ns = loadNpc()
    turnIn()
    local f = turnIn()
    stub.npc.Window.Pick(2)
    frame(30)
    local page = talk()
    local before = R.snapOf(ns, f)
    R.set(ns, "enabled", true)
    T.eq(tiles(page)[1].bg:IsShown(), false, "fixture: dressed")
    R.set(ns, "npcOn", false)
    frame(30)
    R.sameSnap(before, R.snapOf(ns, f), "npc off")
    T.isnil(ns.Windows.QuestHooks().npage, "the talk hook ended")
    T.falsy(DUI.APIReport.Painting("questitem"), "no tile paint left with the journal's tiles not shown")
    for _, b in ipairs(tiles(page)) do
        T.eq(b.bg:IsShown(), true, "Daylight UI's tile background back")
        T.eq(b.edge:IsShown(), true, "Daylight UI's ring back")
        local h = housing(b)
        T.falsy(h.well:IsShown() or anyShown(h.edges) or anyShown(h.ring) or h.tint:IsShown(), "no PinnoUI piece")
    end
    T.eq(ns.Windows.Pending(), 0)
    R.set(ns, "npcOn", true)
    T.truthy(ns.Windows.QuestHooks().npage, "the talk hook again")
    T.eq(tiles(page)[1].bg:IsShown(), false, "dressed again")
    R.set(ns, "enabled", false)
    frame(30)
    R.sameSnap(before, R.snapOf(ns, f), "windows off")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("parts npc: without the NPC internals the talk pages stay Daylight UI's; the shell still dresses", function()
    local DUI, ns = loadNpc()
    local mod = DaylightUI:GetModule("NPC")
    mod.enabled = false
    R.set(ns, "enabled", true)
    local f = turnIn()
    R.dressedAs(DUI, ns, f, R.NPC, "the shell is the public paint's")
    T.isnil(ns.Windows.QuestHooks().npage, "no talk hook")
    T.eq(tiles(talk())[1].bg:IsShown(), true, "Daylight UI's tiles")
    T.eq(talk().foot.frame.line:IsShown(), true, "Daylight UI's footer line")
    T.falsy(DUI.APIReport.Painting("questitem"), "no tile paint: the quest page is not here either")
    mod.enabled = true

    -- The timed looks for the internals ran out in the frames above; the next windows setting
    -- reads them again.

    R.set(ns, "hoverAlpha", 0.2)
    stub.npc.Window.Refill()
    frame(30)
    T.truthy(ns.Windows.QuestHooks().npage, "the internals back: the talk hook made")
    T.eq(tiles(talk())[1].bg:IsShown(), false, "and the page dressed")
    R.noErrors()
end)

-- == Scope ==

T.test("parts npc: the scope check names only Style.WINDOW.hosts windows; another window's tile is not on the NPC window's switch", function()
    local _, ns = loadNpc()
    turnIn()
    local b = tiles(talk())[1]
    T.eq(ns.Windows.Scope(b), "npc", "an NPC tile")
    T.eq(ns.Windows.Scope(DaylightUINpcScene.pages.talk), "npc", "the scene's page")
    local loose = CreateFrame("Frame", nil, UIParent)
    local child = CreateFrame("Button", nil, loose)
    T.isnil(ns.Windows.Scope(child), "a frame outside every host window")
    local mail = CreateFrame("Frame", "DaylightUIMailTest", UIParent)
    T.isnil(ns.Windows.Scope(CreateFrame("Frame", nil, mail)), "a window not in the hosts list")
    T.isnil(ns.Windows.Scope(nil))

    -- A Stack tile outside the NPC window follows Everything else (WindowInsides.lua).

    R.set(ns, "enabled", true)
    local P = DaylightUI.Win.Parts
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(400, 400)
    local s = P.Stack(host, {})
    s.Begin(s)
    local list = s.Items(s, { { name = "Elsewhere", quality = 3 } })
    s.End(s)
    P.PaintPick(list[1], true, true)
    frame(10)
    R.set(ns, "npcOn", false)
    frame(5)
    T.eq(list[1].bg:IsShown(), false, "the NPC window's switch does not reach it")
    R.set(ns, "otherOn", false)
    frame(5)
    T.eq(list[1].bg:IsShown(), true, "Everything else does")
    T.near(R.vc(list[1].pick)[4], 0.16, 1e-6, "and Daylight UI's own wash is back")
    R.noErrors()
end)

-- == The journal's reward tiles ==

T.test("parts npc: the journal's reward tiles take 043-D's tile on the quest details' values", function()
    local Q = require("quests_world")
    local DUI, ns, qns = Q.load()
    local f = Q.open(qns)
    qns.Journal.ShowQuest(1)
    Q.settle()
    local ts = Q.pieces(f, function(p) return p.bg ~= nil and p.pick ~= nil and p.well ~= nil end)
    T.truthy(#ts > 0, "fixture: reward tiles")
    local before = R.snap(f.quest)
    Q.set(ns, "enabled", true)
    local accent = R.classColor(ns)
    for _, b in ipairs(ts) do
        T.eq(b.bg:IsShown(), false, "Daylight UI's tile background hidden")
        local h = housing(b)
        R.near(R.vc(h.well), ns.Style.Hex("77757a"), "tile #77757a")
        T.near(R.vc(h.well)[4], 0.10, 1e-6, "tile 10%")
        R.near(R.vc(h.edges[1]), accent, "border in the class color")
        T.near(R.vc(h.edges[1])[4], 0.18, 1e-6, "border 18%")
        T.falsy(anyShown(h.ring), "the log's rewards are never picked")
        b:GetScript("OnEnter")(b)
        T.truthy(h.tint:IsShown(), "hover")
        T.near(R.vc(h.tint)[4], 0.12, 1e-6, "hover 12%")
        b:GetScript("OnLeave")(b)
        T.falsy(h.tint:IsShown())
    end
    Q.set(ns, "tileAlpha", 0.5)
    T.near(R.vc(housing(ts[1]).well)[4], 0.5, 1e-6, "the details tile layer")
    Q.set(ns, "detailsOn", false)
    for _, b in ipairs(ts) do T.eq(b.bg:IsShown(), true, "Daylight UI's tile back") end
    R.sameSnap(before, R.snap(f.quest), "details off")
    T.eq(ns.Windows.Pending(), 0)
    if GameTooltip then GameTooltip:Hide() end
    R.noErrors()
end)

T.test("parts npc: a quest's tag beside its row and under its title takes the tracker's tag look, and goes back", function()
    local _, ns = loadNpc()
    NW.tags[60] = 81
    R.set(ns, "enabled", true)
    local function look(tag, what)
        local shell = DaylightUI.Style.GetShell(tag)
        T.falsy(shell:IsShown(), what .. ": Daylight UI's box hidden")
        local fill = own(tag, "BACKGROUND", -7)[1]
        T.truthy(fill, what .. ": PinnoUI's fill")
        R.near(R.vc(fill), ns.Style.Hex("6a9de5"), what .. ": blue")
        T.near(R.vc(fill)[4], 0.30, 1e-6, what .. ": 30%")
        local cut = DaylightUI.Widgets.TAG_SLANT
        local a, d = fill.__vertexOffsets[1], fill.__vertexOffsets[4]
        T.near(a[1], cut, 1e-6, what .. ": the top left corner leans in as Daylight UI's")
        T.near(d[1], -cut, 1e-6, what .. ": and the bottom right")
        return fill, shell
    end
    NW.Gossip(GOSSIP)
    frame(30)
    local tag
    for _, r in ipairs(rows(talk())) do if r.tag and r.tag:IsShown() then tag = r.tag end end
    T.truthy(tag, "fixture: a tagged row")
    local ink = R.vc({ GetVertexColor = function() return tag.text:GetTextColor() end })
    local fill, shell = look(tag, "a row's")
    R.set(ns, "trackerTagColor", { 0.2, 0.4, 0.6 })
    R.set(ns, "trackerTagAlpha", 0.5)
    R.near(R.vc(fill), { 0.2, 0.4, 0.6 }, "a color picked for the tracker's")
    T.near(R.vc(fill)[4], 0.5, 1e-6, "its opacity")
    R.near({ tag.text:GetTextColor() }, ink, "the word keeps its color")
    R.set(ns, "npcOn", false)
    T.truthy(shell:IsShown(), "off: Daylight UI's box")
    T.falsy(fill:IsShown(), "off: PinnoUI's gone")
    R.set(ns, "npcOn", true)
    R.set(ns, "trackerTagColor", nil)
    R.set(ns, "trackerTagAlpha", nil)
    NW.Quest("DETAIL", NW.Candles({ level = 6 }))
    frame(30)
    local under = pieces(talk(), function(p) return p.tag and p.tag:IsVisible() end)[1]
    T.truthy(under, "fixture: a tag under the title")
    look(under.tag, "a title's")
    NW.tags[60] = nil
    R.noErrors()
end)
