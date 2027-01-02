local stub = require("stub")
local W = require("banner_world")

-- "K.O.!" with the boss's name after a dungeon or raid boss dies (PenUltimateUI/Popups/BossDown.lua), and the game's own banner out of its way.

local where

-- The game's banner (Blizzard_FrameXML BossBannerToast.lua): its state and loot, as its own code leaves them.
local function banner()
    local b = CreateFrame("Frame", "BossBanner", UIParent)
    b.pendingLoot, b.lootShown = {}, 0
    _G.BossBanner_SetAnimState = function(self, state) self.animState = state end
    table.insert(stub.onReset, function() _G.BossBanner, _G.BossBanner_SetAnimState = nil, nil end)
    return b
end

local function load(o)
    local game
    local w = W.load({ before = function()
        game = banner()
        where = "party"
        local was = IsInInstance
        _G.IsInInstance = function() return where ~= "none", where end
        table.insert(stub.onReset, function() _G.IsInInstance = was end)
    end, version = o and o.version })
    stub.timeTimers = true
    return w, w.ns.BossDown, game
end

local function kill(name) stub.FireEvent("BOSS_KILL", 1144, name) end
local function wait(s)
    for _ = 1, math.floor(s * 10 + 0.5) do
        stub.Advance(0.1)
        stub.RunTimers()
    end
end
local function up(B) return B.Live().pow.front:IsShown() end
local function noErrors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

T.test("boss down: K.O.! lands as a boss dies in a dungeon or raid, its name comes under it, and both go", function()
    local w, B = load()
    local S = w.ns.Style
    for _, kind in ipairs({ "party", "raid" }) do
        where = kind
        kill("Edwin VanCleef")
        local v = B.Live()
        T.truthy(up(B), kind)
        T.eq(v.pow.fs:GetText(), "K.O.!")
        T.rgb({ v.pow.art[2]:GetVertexColor() }, S.Hex("e5302a"))
        T.falsy(v.plate:IsShown(), "the name a moment later")
        wait(0.3)
        T.truthy(v.plate:IsShown())
        T.eq(v.name:GetText(), "Edwin VanCleef")
        T.rgb({ v.name:GetTextColor() }, S.COMIC.ink)
        T.truthy(v.plate:GetWidth() > v.name:GetStringWidth(), "its card holds it")
        wait(5)
        T.falsy(up(B) or v.plate:IsShown(), "gone")
    end
    noErrors()
end)

T.test("boss down: none outside a dungeon or raid, or with the switch or the banners off", function()
    local w, B = load()
    for _, kind in ipairs({ "none", "pvp", "arena" }) do
        where = kind
        kill("Azuregos")
        T.falsy(up(B), kind)
    end
    where = "party"
    for _, key in ipairs({ "bossOn", "enabled" }) do
        kill("Rhahk'Zor")
        T.truthy(up(B))
        w:set(key, false)
        wait(1)
        T.falsy(up(B) or B.Live().plate:IsShown(), key .. " off takes it away")
        kill("Sneed")
        T.falsy(up(B), key .. " off")
        w:set(key, true)
    end
    noErrors()
end)

T.test("boss down: a hidden name is left out, and never looked at", function()
    local _, B = load()
    kill(stub.Secret("Edwin VanCleef"))
    T.truthy(up(B), "K.O.! all the same")
    wait(1)
    T.falsy(B.Live().plate:IsShown(), "no card")
    noErrors()
end)

T.test("boss down: a level up goes first, and one it drove away at once comes back after it", function()
    local w, B = load()
    local function level() w.L.LevelUp.Play(28, 18, 15, 1, 0, 2, 0, 1, 0) end
    local function run(s)
        for _ = 1, s do
            wait(1)
            w:settle()
        end
    end
    level()
    kill("Gilnid")
    T.falsy(up(B), "it waits")
    run(9)
    T.truthy(up(B), "after the level up")
    T.eq(B.Live().name:GetText(), "Gilnid")
    run(6)
    kill("Mr. Smite")
    wait(0.5)
    level()
    wait(0.5)
    T.falsy(up(B), "it makes room")
    run(8)
    T.truthy(up(B), "and comes back")
    T.eq(B.Live().name:GetText(), "Mr. Smite")
    run(6)
    kill("Cookie")
    wait(3)
    level()
    run(9)
    T.falsy(up(B), "one that had its time does not")
    noErrors()
end)

T.test("boss down: the game's banner is out of sight for the kill, and whole for its loot", function()
    local w, _, b = load()
    local set = BossBanner_SetAnimState
    set(b, 1)
    T.eq(b:GetAlpha(), 0, "the kill")
    set(b, 3)
    T.eq(b:GetAlpha(), 0, "no loot")
    b.pendingLoot[1] = {}
    set(b, 3)
    T.eq(b:GetAlpha(), 1, "loot")
    b.pendingLoot[1], b.lootShown = nil, 1
    set(b, 6)
    T.eq(b:GetAlpha(), 1, "till it is gone")
    b.lootShown = 0
    where = "none"
    set(b, 1)
    T.eq(b:GetAlpha(), 1, "a boss in the open is the game's")
    where = "party"
    w:set("bossOn", false)
    set(b, 1)
    T.eq(b:GetAlpha(), 1, "and with the switch off")
    noErrors()
end)

T.test("boss down: its page draws the sample with the live colors", function()
    local w = load()
    w.ns.Workspace.Open("banners")
    for _, s in ipairs(T.sections(w.ns.Workspace.Window())) do if s.text:GetText() == "Boss down" then s:GetScript("OnClick")() end end
    stub.RunTimers()
    local o = w.ns.WorkspaceBannersPreview.Last("boss")[1]
    T.eq(o.pow.fs:GetText(), "K.O.!")
    w:set("bossBurstColor", { 0.2, 0.4, 0.6 })
    w.ns.Workspace.Refresh()
    stub.RunTimers()
    T.rgb({ o.pow.art[2]:GetVertexColor() }, { 0.2, 0.4, 0.6 })
    noErrors()
end)
