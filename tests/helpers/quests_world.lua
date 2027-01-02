local stub = require("stub")
local R = require("reach")

-- Shared checks for the quest surfaces (docs/tasks/p3-quests.yaml): a fake quest world with the
-- journal, the tracker and its card, PenUltimate UI loaded on it, and the looks each surface should wear.

local QW = require("questworld")
local Q = {}

Q.QUESTS = {
    QW.quest(1, "Princess Must Die!", { zone = "Elwynn Forest", level = 10, elite = true,
        text = "A great sow named Princess...", objs = { { text = "Brass Collar: 0/1", have = 0, need = 1 } }, xp = 840,
        rewards = { { name = "Stonefield Wrap", icon = 1, count = 1, quality = 2, itemID = 101 } },
        choices = { { name = "Farmhand Gloves", icon = 2, count = 1, quality = 2, itemID = 102 } } }),
    QW.quest(2, "Kobold Candles", { zone = "Elwynn Forest", level = 7, complete = true, turnIn = "Return to William." }),
    QW.quest(3, "Westfall Stew", { zone = "Westfall", level = 12,
        objs = { { text = "Okra: 1/3", have = 1, need = 3 }, { text = "Murloc Eye: 3/3", have = 3, need = 3 } } }),
}

-- Daylight UI and PenUltimate UI in the quest world, the map built. saved: DaylightUIDB at login. before: runs once the
-- fake game stands, before the addons load.
function Q.load(opts)
    opts = opts or {}
    local world = QW.world({ quests = opts.quests or Q.QUESTS, zone = "Elwynn Forest", map = true })
    local DUI, ns = stub.LoadPlugin({ module = true, quests = true, before = function()
        stub.addonMeta.DaylightUI = { Version = opts.version or "3.4" }
        if opts.saved then _G.DaylightUIDB = opts.saved end
        world()
        if opts.before then opts.before() end
    end })
    stub.RunTimers()
    return DUI, ns, stub.quests
end

-- Frames' motion run to its end.
function Q.settle(n)
    for _ = 1, n or 40 do
        stub.RunTimers()
        local m = DaylightUI.Motion.Driver()
        if m then stub.RunOnUpdate(m, 1 / 30) end
        local d = DaylightUI.Win.Feel and DaylightUI.Win.Feel.Driver and DaylightUI.Win.Feel.Driver()
        if d then stub.RunOnUpdate(d, 1 / 30) end
        local a = stub.quests and stub.quests.Animate and stub.quests.Animate.driver
        if a then stub.RunOnUpdate(a, 1 / 30) end
    end
end

-- The fake game lays nothing out: the journal takes the panel's size, as its anchors give it in
-- game (Journal.lua 1600, f:SetAllPoints(qm)).
function Q.open(qns)
    QW.ShowLog(true)
    Q.settle()
    local f = qns.Journal.frame
    f:SetSize(QuestMapFrame:GetWidth(), QuestMapFrame:GetHeight())
    Q.settle()
    return f
end

-- The tracker's box at the size its anchors give it in game round the list (Tracker.lua 501-509),
-- PenUltimate UI's body at the size its own anchors on the list give it, and the size change the body
-- hears as the client lays it out.
function Q.layoutBox(ns, Tr)
    local px, top, bottom = Tr.BOX_PAD[1], Tr.BOX_PAD[2], Tr.BOX_PAD[3]
    Tr.box:SetSize(Tr.view:GetWidth() + 2 * px, Tr.view:GetHeight() + top + bottom)
    local b = ns.Windows.Body(Tr.holder)
    if not b then return end
    local p1, rel1, _, x1, y1 = b:GetPoint(1)
    local p2, rel2, _, x2, y2 = b:GetPoint(2)
    if p1 == "TOPLEFT" and p2 == "BOTTOMRIGHT" and rel1 == Tr.view and rel2 == Tr.view then
        b:SetSize(Tr.view:GetWidth() + x2 - x1, Tr.view:GetHeight() + y1 - y2)
    end
    local f = b:GetScript("OnSizeChanged")
    if f then f(b) end
end

-- How far PenUltimate UI's tracker body reaches above the list's top, from its anchors.
function Q.bodyTop(ns, Tr)
    local b = ns.Windows.Body(Tr.holder)
    for i = 1, b:GetNumPoints() do
        local p, rel, _, _, y = b:GetPoint(i)
        if p == "TOPLEFT" and rel == Tr.view then return y end
        if p == "TOPLEFT" and rel == Tr.box then return Tr.BOX_PAD[2] + y end
    end
end

function Q.set(ns, key, v)
    R.set(ns, key, v)
    Q.settle()
end

-- A surface's resolved values (the class pair as the accent).
function Q.values(ns, surface)
    local class = select(2, UnitClass("player"))
    local v = ns.Style.WindowValues(function(k) return ns.Get("windows." .. k) end, class)
    return (surface == "tracker" or surface == "card") and v.tracker or v
end

function Q.row(f, id)
    for _, p in ipairs(f.list.stack.pieces) do if p.quest and p.quest.id == id then return p end end
end

function Q.zone(f)
    for _, p in ipairs(f.list.stack.pieces) do if p.zone and p:IsShown() then return p end end
end

function Q.pieces(f, test)
    local out = {}
    for _, p in ipairs(f.quest.stack.pieces) do if p:IsShown() and test(p) then out[#out + 1] = p end end
    return out
end

-- The journal as Daylight UI drew it, PenUltimate UI's body left out.
function Q.snap(ns, f) return R.snapOf(ns, f) end

-- The tracker's header block.
function Q.header(T)
    for _, c in ipairs({ T.content:GetChildren() }) do if c.kind == "header" then return c end end
end

-- A shown tracker row of quest id.
function Q.trackerRow(T, id) return T.frames["quest:" .. id] end

-- What a texture shows: { r, g, b, a } from its vertex color.
function Q.vc(t) return { t:GetVertexColor() } end

function Q.near(a, b, what) R.near(a, b, what) end

-- Daylight UI's look on the journal, as found.
function Q.journalNative(ns, f, what)
    T.eq(f.bg:IsShown(), true, what .. ": Daylight UI's journal background")
    local b = ns.Windows.Body(f)
    T.truthy(b == nil or not b:IsShown(), what .. ": no PenUltimate UI body")
end

-- Journal f dressed with values v (a surface's): its background hidden under PenUltimate UI's body.
function Q.bodyAs(ns, f, v, what)
    local b = ns.Windows.Body(f)
    T.truthy(b and b:IsShown(), what .. ": PenUltimate UI's body")
    T.falsy(b:IsMouseEnabled(), what .. ": the body takes no clicks")
    local well = Q.vc(b.housing.well)
    Q.near(well, v.body.color, what .. ": background color")
    T.near(well[4], v.body.alpha, 1e-6, what .. ": background opacity")
    return b
end

return Q
