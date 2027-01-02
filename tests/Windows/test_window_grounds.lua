local stub = require("stub")
local R = require("reach")
local PW = require("craftworld")
local BW = require("bookworld")
local NW = require("npcworld")
local Q = require("quests_world")
local L = require("parts_lists")
require("former_look").Use()

-- No housing of the window files (Windows.lua, WindowLists.lua) is art on a child frame at or below its
-- parent's level (docs/tasks/parts-housing-own.yaml): the client can put such a frame back over what
-- stands on its parent. The fake game keeps every level as set, so this is a rule on how they are built.

-- Runs fn and returns the frames the window files made in it (Render's views for them included).
local function made(fn)
    local out, create = {}, _G.CreateFrame
    _G.CreateFrame = function(...)
        local f = create(...)
        local at = debug.traceback("", 2)
        if at:find("Windows/Windows.lua", 1, true) or at:find("Windows/WindowLists.lua", 1, true) then
            if at:find("PenUltimateUI[/\\]Windows[/\\]Window") then out[#out + 1] = f end
        end
        return f
    end
    local ok, err = pcall(fn)
    _G.CreateFrame = create
    if not ok then error(err, 0) end
    return out
end

local function textures(f)
    local n = 0
    for _, r in ipairs({ f:GetRegions() }) do if r:GetObjectType() == "Texture" then n = n + 1 end end
    return n
end

local function grounded(frames, what)
    T.truthy(#frames > 0, what .. ": fixture: frames made")
    for _, f in ipairs(frames) do
        local p = f:GetParent()
        T.truthy(textures(f) == 0 or p == nil or f:GetFrameLevel() > p:GetFrameLevel(),
            what .. ": art on a child frame at level " .. f:GetFrameLevel() .. ", its parent at " .. (p and p:GetFrameLevel() or -1))
    end
end

-- Switches the windows on over an open page, and off again.
local function run(ns, id, open)
    local frames = made(function()
        R.set(ns, "enabled", true)
        open()
    end)
    grounded(frames, id)
end

T.test("window grounds: Professions' body, buttons, search and quantity box", function()
    local _, ns = R.load(PW.world({}))
    L.ns = ns
    run(ns, "craft", function()
        PW.Open(197)
        L.frame(30)
    end)
    local n = stub.craft
    local b = n.Make.foot.buttons[1]
    local o = L.housing(b)
    T.eq(o.well:GetParent(), b, "a button's background is the button's own")
    T.eq(o.edges.top:GetParent(), b, "and its border")
    local e = n.List.pane.search
    for _, k in ipairs({ "left", "right", "top", "bottom" }) do
        T.eq(ns.Windows.Field(e).line[k]:GetParent(), e, "the search's typing line is the box's own")
    end
    T.eq(ns.Windows.Field(n.Make.box.num).well:GetParent(), n.Make.box.num, "the quantity box's background is its own")
    R.under(ns.Windows.Body(n.Window.frame), n.Window.frame, "Professions")
    R.noErrors()
end)

T.test("window grounds: the Spellbook, the NPC window and the quest surfaces", function()
    local _, ns = R.load(BW.world({}))
    L.ns = ns
    run(ns, "book", function()
        BW.Open(BW.SPELLBOOK)
        L.frame(30)
        BW.Open(BW.TALENTS)
        L.frame(30)
    end)
    _, ns = R.load(NW.world({}))
    run(ns, "npc", function()
        NW.Quest("COMPLETE", NW.Candles())
        L.frame(30)
        NW.Merchant()
        L.frame(30)
    end)
    local qns
    _, ns, qns = Q.load()
    run(ns, "quests", function()
        Q.open(qns)
        qns.Journal.ShowQuest(3)
        Q.settle()
    end)
    R.noErrors()
end)

-- A button's housing is under every piece of it Daylight UI draws, and is gone when given back.
T.test("window grounds: Daylight UI's pieces of a button stay over the housing, and it goes back exactly", function()
    local _, ns = R.load(PW.world({}))
    L.ns = ns
    PW.Open(197)
    L.frame(30)
    local b = stub.craft.Make.foot.buttons[1]
    local before = {}
    for _, r in ipairs({ b:GetRegions() }) do before[r] = r:IsShown() end
    R.set(ns, "enabled", true)
    local o = L.housing(b)
    local mine = { [o.well] = true, [o.tint] = true }
    for _, t in ipairs({ o.edges.top, o.edges.bottom, o.edges.left, o.edges.right }) do mine[t] = true end
    local rank = { BACKGROUND = 0, BORDER = 100, ARTWORK = 200, OVERLAY = 300, HIGHLIGHT = 400 }
    local function at(r)
        local layer, sub = r:GetDrawLayer()
        return rank[layer] + (sub or 0)
    end
    local top = -100
    for t in pairs(mine) do top = math.max(top, at(t)) end
    for r in pairs(before) do
        if r:IsShown() then T.truthy(at(r) > top, "a shown piece of the button's is over the housing") end
    end
    R.set(ns, "enabled", false)
    L.frame(5)
    for t in pairs(mine) do T.eq(t:IsShown(), false, "the housing gone") end
    for r, shown in pairs(before) do T.eq(r:IsShown(), shown, "Daylight UI's piece as found") end
    R.noErrors()
end)

T.test("window grounds: a protected button takes no texture in a fight, and its housing after it", function()
    local _, ns = R.load(PW.world({}))
    L.ns = ns
    R.set(ns, "enabled", true)
    R.set(ns, "otherOn", false)     -- WindowButtons.lua, which draws a button before a footer takes it, stays out
    PW.Open(197)
    L.frame(30)
    local foot = stub.craft.Make.foot.frame
    local plain, secure = DaylightUI.Widgets.Button(foot, "Plain"), DaylightUI.Widgets.Button(foot, "Secure")
    rawset(secure, "__protected", true)
    local count = #{ secure:GetRegions() }
    local dress = ns.Windows.Kit.Button
    stub.combat = true
    dress(plain, "cfoot", "shared")
    dress(secure, "cfoot", "shared")
    T.truthy(L.housing(plain), "a plain button is dressed in a fight")
    T.isnil(L.housing(secure), "a protected one is not")
    T.eq(#{ secure:GetRegions() }, count, "no texture made on it")
    T.eq(secure.outline:IsShown(), true, "Daylight UI's look stays")
    stub.combat = false
    dress(secure, "cfoot", "shared")
    L.button(ns, secure, "after the fight")
    R.noErrors()
end)
