local stub = require("stub")
local H = require("pu_harness")
local S = require("secret_scan")

-- The experience bar's game reads test for a secret before they compare, index or evaluate the
-- value (docs/tasks/xp-secret-reads.yaml). A secret quest count gives no banked XP; a secret
-- faction record, name or threshold shows no reputation. The fake game cannot trap ~= nil or a
-- truth test on a secret, so the source is scanned too. Each count and field is declared before
-- it is touched, and the shared scanner (secret_uses.lua) finds no read it cannot prove plain.

local function game(o)
    _G.UnitXP = function() return o.xp or 600 end
    _G.UnitXPMax = function() return o.max or 1000 end
    _G.GetXPExhaustion = function() return o.rested end
    _G.UnitLevel = function() return o.level or 52 end
    _G.GetMaxPlayerLevel = function() return o.cap or 60 end
end

-- One ready quest worth 100 XP. count gives GetNumQuestLogEntries' two returns.
local function questLog(count)
    _G.C_QuestLog = {
        GetNumQuestLogEntries = count,
        GetInfo = function(i) return i == 1 and { questID = 1, isHeader = false } or nil end,
        IsComplete = function(id) return id == 1 end,
        ReadyForTurnIn = function() return false end,
        IsFailed = function() return false end,
    }
    _G.GetQuestLogRewardXP = function(id) return id == 1 and 100 or nil end
end

local function load(o)
    o = o or {}
    game(o)
    local _, ns = stub.LoadPlugin({ module = true, infopanel = true })
    return ns
end

-- The banked lane of the comic look while it is drawn, or nil.
local function banked(b)
    local lane = b.comic.parts.banked.base
    return lane:IsShown() and lane or nil
end

-- Client frames until the bar's driver stops, so a glide lands (at most 10 s of them).
local function settle(b)
    for _ = 1, 600 do
        if not b.frame:GetScript("OnUpdate") then return end
        stub.Advance(1 / 60)
        for _, d in ipairs(H.OnUpdateFrames()) do
            if d.frame.__scripts.OnUpdate == d.fn then d.fn(d.frame, 1 / 60) end
        end
    end
end

T.test("xp secret reads: a secret second quest count gives no banked XP and the refresh completes", function()
    questLog(function() return 1, 1 end)
    local ns = load()
    T.eq(ns.XPBar.Read().banked, 100, "a plain count banks the ready quest")
    ns.XPBar.Draw()
    local b = ns.XPBar.Bar()
    T.truthy(banked(b), "a plain count draws the banked lane")
    questLog(function() return 1, stub.Secret(1) end)
    local ok, d = pcall(ns.XPBar.Read)
    T.truthy(ok, tostring(d))
    T.eq(tostring(d.known) .. " " .. d.banked, "false 0", "no banked XP")
    ok = pcall(ns.XPBar.Draw)
    T.truthy(ok, "the bar draws")
    T.truthy(b.frame:IsShown(), "and shows")
    T.isnil(banked(b), "the banked lane goes")
    questLog(function() return 1, 1 end)
    T.eq(ns.XPBar.Read().banked, 100, "a plain count banks again")
    ns.XPBar.Draw()
    settle(b)
    T.truthy(banked(b), "and draws the banked lane again")
    _G.C_QuestLog, _G.GetQuestLogRewardXP = nil, nil
end)

T.test("xp secret reads: at the cap a secret faction record, name or threshold shows no reputation", function()
    local ns = load({ level = 60, cap = 60 })
    local function record(o)
        local r = { name = "Argent Dawn", reaction = 6, currentReactionThreshold = 3000, nextReactionThreshold = 9000,
                    currentStanding = 6000 }
        for k, v in pairs(o) do r[k] = v end
        return r
    end
    local function watch(rep) _G.C_Reputation = { GetWatchedFactionData = function() return rep end } end
    _G.FACTION_BAR_COLORS = { [6] = { r = 0.3, g = 0.7, b = 0.5 } }
    local b = ns.XPBar.Bar()
    watch(record({}))
    ns.XPBar.Draw()
    T.truthy(b.frame:IsShown(), "a plain record shows")
    T.eq(stub.Text(b.left), "Argent Dawn", "the faction name")
    for _, case in ipairs({
        { "a secret record", stub.Secret(record({})) },
        { "a secret name", record({ name = stub.Secret("Argent Dawn") }) },
        { "a secret current threshold", record({ currentReactionThreshold = stub.Secret(3000) }) },
        { "a secret next threshold", record({ nextReactionThreshold = stub.Secret(9000) }) },
    }) do
        watch(case[2])
        local ok, d = pcall(ns.XPBar.Read)
        T.truthy(ok, case[1] .. ": " .. tostring(d))
        T.isnil(d, case[1] .. ": no reputation")
        ok = pcall(ns.XPBar.Draw)
        T.truthy(ok, case[1] .. ": the bar draws")
        T.falsy(b.frame:IsShown(), case[1] .. ": and hides")
        watch(record({}))
        ns.XPBar.Draw()
        T.truthy(b.frame:IsShown(), case[1] .. ": a plain record shows again")
    end
    _G.C_Reputation, _G.FACTION_BAR_COLORS = nil, nil
end)

-- == Source scan ==

-- The code of XPBar.lua's function header starts, comments cut.
local function body(header)
    return (S.body("InfoBars/XPBar.lua", header):gsub("%-%-[^\n]*", ""))
end

-- Problems with local n in text src: after its declaration, a touch other than type(n) before
-- the first secret(n) or plain(n), or no such test at all.
local function firstTouch(src, n)
    local bad, decl = {}, true
    local at = 1
    while true do
        local s, e = src:find("%f[%w_]" .. n .. "%f[^%w_]", at)
        if not s then break end
        at = e + 1
        local before = src:sub(1, s - 1)
        if before:match("%.$") then
            -- A field with the same name is another value.
        elseif decl then
            decl = false
            local line = before:match("[^\n]*$")
            if not line:match("^%s*local%s") then bad[#bad + 1] = n .. ": first seen outside its declaration" end
        elseif before:match("secret%($") or before:match("plain%($") then
            return bad
        elseif not before:match("type%($") then
            local line = (before:match("[^\n]*$") .. src:sub(s):match("^[^\n]*"))
            bad[#bad + 1] = n .. " touched before its secret test: " .. line:gsub("^%s+", "")
            return bad
        end
    end
    bad[#bad + 1] = n .. ": no secret test"
    return bad
end

T.test("xp secret reads: XPBar.Banked tests each quest count for a secret before it touches it", function()
    local src = body("function XPBar.Banked()")
    T.truthy(#src > 0, "XPBar.Banked found")
    local bad = {}
    for _, n in ipairs({ "shown", "quests" }) do
        for _, p in ipairs(firstTouch(src, n)) do bad[#bad + 1] = p end
    end
    for _, p in ipairs(S.scan("xpbar", "InfoBars/XPBar.lua", "function XPBar.Banked()", { "shown", "quests" })) do
        bad[#bad + 1] = p
    end
    T.eq(table.concat(bad, "\n"), "", "every quest count tested first")
end)

T.test("xp secret reads: XPBar.ReadRep tests the faction record, name and thresholds for a secret first", function()
    local src = body("function XPBar.ReadRep(level)")
    T.truthy(#src > 0, "XPBar.ReadRep found")
    local bad = {}
    for _, n in ipairs({ "rep", "name", "lo", "hi" }) do
        for _, p in ipairs(firstTouch(src, n)) do bad[#bad + 1] = p end
    end
    local names = { "rep", "rep.*", "name", "lo", "hi" }
    for _, p in ipairs(S.scan("xpbar", "InfoBars/XPBar.lua", "function XPBar.ReadRep(level)", names)) do bad[#bad + 1] = p end
    T.eq(table.concat(bad, "\n"), "", "every faction read tested first")
end)
