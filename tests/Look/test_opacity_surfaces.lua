local stub = require("stub")
local O = require("opacity_audit")
local M = require("opacity_units")
local S = require("surface_parity")

-- Every opacity of the other pages (opacity_audit.lua). tabs: these tabs alone, where a page has others of Daylight UI's settings for
-- what it draws itself.

local function test(words, load, pages, known, setup, tabs)
    T.test("opacity: " .. words .. ": 100% is full and 0% is none", function()
        local w, rows = load(), {}
        for _, id in ipairs(pages) do
            for _, r in ipairs(O.page(w, id, { setup = setup, tabs = tabs })) do rows[#rows + 1] = r end
        end
        O.check(rows, known)
    end)
end
local function parity(name, o) return function() return O.whole(require(name .. "_parity").load(o)) end end

-- World w with settings of its own: set(ns).
local function with(load, set)
    return function()
        local w = load()
        set(w.ns)
        return w
    end
end
local FADE = { { "^Visibility / Fade", "the whole part's; Daylight UI's fade takes it as it is" } }

test("nameplates", with(parity("plates", { points = true, module = true }), function(ns) ns.Daylight.SetOwn("plates.hatch", true) end), { "plates" }, {
    { "Well opacity", "Daylight UI's own background is back at 0%, as its description says", 1, 0.8 },
    { "Face opacity", "Daylight UI's own health color is back at 0%, as its description says", 1, 1 },
    { "Crest opacity", "Daylight UI's own mark is back at 0%, as its description says", 1, 1 },
    { "Threat fill opacity", "Plates.lua draws the face at it in a group" }, { "Quest color opacity", "Plates.lua draws the face at it on a quest's mob" },
}, nil, { "General", "Body", "Rail", "Combo points" })
test("buffs", parity("buffs"), { "buffs" }, {
    { "^General / Paper tags / Tag opacity", "the strip behind a live time lies under a solid tag alone (AuraPaper.lua)", 1, 0, bent = 0.5 },
}, nil, { "General" })
test("tooltips", parity("tooltips", "rich"), { "tooltips" })
test("minimap", parity("minimap"), { "minimap" })
-- What only retail's pages have. The fake game has no quest symbols of its own: one stands in.
local RETAIL = os.getenv("PINNOUI_GAME") == "retail"
local function onRetail(rows, known)
    for _, row in ipairs(RETAIL and rows or {}) do known[#known + 1] = row end
    return known
end
local function symbols()
    if RETAIL then _G.QuestUtil = { GetQuestIconOffer = function() return "Interface/GossipFrame/AvailableQuestIcon" end } end
end

test("text banners", parity("banners"), { "banners" }, onRetail({
    { "^Talking head / Card and colors / Panel", "the whole panel's, over its shadow's own", all = true },
    { "^Talking head / Card and colors / Voice line", "the whole line's, over its printed dots' own", all = true },
}, {
    { "[Cc]ard %(%%%)$", "the whole card's, over its shadow's and its lines' own", all = true }, { " / Bar %(%%%)$", "the whole bar's, over its shadow's own", all = true },
    { "^Level up / Card and colors / Glow and flash", "Daylight UI's own glow, which it fades itself, as its description says", 0.45 },
    { "^Zone title / Card and colors / Glow and flash", "Daylight UI's, off until its haze or gem is on" },
    { "^Reputation / Card and colors / Glow and flash", "Daylight UI's own", 0.3 },
    not RETAIL and { "^Flight landing / Card and colors / Glow and flash", "Daylight UI's own", 0.35 } or nil,
}))
test("portraits", with(M.load, function(ns)
    for _, k in ipairs({ "player", "target" }) do ns.Daylight.SetOwn("portraits." .. k, true) end
end), { "portraits" })
test("windows", with(M.load, symbols), { "windows" }, onRetail({
    { "Zone name tag", "a tag beside it moves with its words, at its own opacity", 1, 0.3 },
}, {}), nil, { "Shared look", "Quest tracker" })

local function xp(look)
    return function()
        _G.UnitXP, _G.UnitXPMax, _G.GetXPExhaustion = function() return 600 end, function() return 1000 end, function() return 200 end
        _G.UnitLevel, _G.GetMaxPlayerLevel = function() return 52 end, function() return 60 end
        local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, before = S.before })
        ns.XPBar.Set("look", look)
        for _, k in ipairs({ "bloom", "ticks" }) do ns.XPBar.Set(k, true) end
        return O.world(DUI, ns)
    end
end
local REP = { { "^Reputation / ", "Daylight UI's own bar and setting" } }
test("experience bar", xp("current"), { "xp" }, M.join(FADE, REP))
test("experience bar, classic", xp("classic"), { "xp" }, M.join(FADE, REP), O.lit())
