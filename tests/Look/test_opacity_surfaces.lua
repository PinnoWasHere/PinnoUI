local stub = require("stub")
local O = require("opacity_audit")
local M = require("opacity_units")
local S = require("surface_parity")

-- Every opacity of the other pages (opacity_audit.lua).

local function test(words, load, pages, known, setup)
    T.test("opacity: " .. words .. ": 100% is full and 0% is none", function()
        local w, rows = load(), {}
        for _, id in ipairs(pages) do
            for _, r in ipairs(O.page(w, id, { setup = setup })) do rows[#rows + 1] = r end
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
-- The bars' dots have an opacity of their own on Global appearance, below 100% as it ships.
local function dots(ns) ns.Links.SetGlobal("panel.barDots", 1) end

local FADE = { { "^Visibility / Fade", "the whole part's; Daylight UI's fade takes it as it is" } }

test("nameplates", with(parity("plates", { points = true, module = true }), function(ns) ns.Daylight.SetOwn("plates.hatch", true) end), { "plates" }, {
    { "Well opacity", "Daylight UI's own background is back at 0%, as its description says", 1, 0.8 },
    { "Face opacity", "Daylight UI's own health color is back at 0%, as its description says", 1, 1 },
    { "Crest opacity", "Daylight UI's own mark is back at 0%, as its description says", 1, 1 },
    { "Threat fill opacity", "Plates.lua draws the face at it in a group" }, { "Quest color opacity", "Plates.lua draws the face at it on a quest's mob" },
})
test("buffs", parity("buffs"), { "buffs" }, {
    { "^General / Paper tags / Tag opacity", "the strip behind a live time lies under a solid tag alone (AuraPaper.lua)", 1, 0, bent = 0.5 },
})
test("tooltips", parity("tooltips", "rich"), { "tooltips" })
test("minimap", parity("minimap"), { "minimap" })
test("text banners", parity("banners"), { "banners" }, {
    { "[Cc]ard %(%%%)$", "the whole card's, over its shadow's and its lines' own", all = true }, { " / Bar %(%%%)$", "the whole bar's, over its shadow's own", all = true },
    { "^Level up / Card and colors / Glow and flash", "Daylight UI's own glow, which it fades itself, as its description says", 0.45 },
    { "^Zone title / Card and colors / Glow and flash", "Daylight UI's, off until its haze or gem is on" },
    { "^Reputation / Card and colors / Glow and flash", "Daylight UI's own", 0.3 }, { "^Flight landing / Card and colors / Glow and flash", "Daylight UI's own", 0.35 },
})
test("portraits", with(M.load, function(ns)
    for _, k in ipairs({ "player", "target" }) do ns.Daylight.SetOwn("portraits." .. k, true) end
end), { "portraits" })
test("windows", M.load, { "windows" })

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
local function meters()
    local DUI, ns = require("threat_world").real({ before = S.before })
    dots(ns)
    return O.world(DUI, ns)
end
local OLD = { { "^Appearance / Opacity / [BSA]", "dims all of the older panel look at once; no layer of its own" } }
test("meters", meters, { "meters" }, M.join(FADE, OLD, {
    { "^Details window / ", "at rest while the window follows its meter; measured below" },
    { "^Appearance / Header texts / [CF]", "the sample draws the label and the clock", 1, 0 },
    { "^Appearance / Header texts / ", "Meter.lua gives the title the value as it is" },
    { "^Appearance / Your total / ", "the readout's; measured below" }, { "^Appearance / Group share / ", "the readout's; measured below" },
    { "^Appearance / Line under ", "the readout's; measured below" } }))
test("threat", meters, { "threat" }, M.join(FADE, OLD, {
    { "^Layout / Dock / Tab opacity", "shown under the pointer; Threat.lua fades it to the value" } }))
T.test("opacity: the meter's personal readout: 100% is full and 0% is none", function()
    local w = meters()
    w.ns.Meter.Set("main", "headerStyle", "readout")
    O.check(O.page(w, "meters", { tabs = { "Appearance" }, only = function(e)
        return e.section == "Your total" or e.section == "Group share" or e.section == "Line under the totals"
    end }))
end)
for style, known in pairs({
    rail = { { "/ Opacity / Overall", "all of the window's", all = true },
        { "/ Opacity / [BSA]", "the panel look's" },
        { "Shadow opacity", "the preview is drawn a little larger with no shadow, so its border line covers more of a pixel", 1, 0.168 } },
    panel = { { "/ Opacity / Overall", "all of the window's", all = true }, { "/ Opacity / Accents", "all its accents'", all = true },
        { "/ Opacity / Supporting", "the older look's tints, each the alpha that gives its color", 0.117 }, { "/ Outlined window / ", "the outlined look's" }, { "/ Header line / ", "the outlined look's" } } }) do
    T.test("opacity: the meter's details window, its own " .. style .. " look: 100% is full and 0% is none", function()
        local DUI, ns = require("threat_world").real({ before = S.before })
        ns.MeterDetails.Set("look", "own")
        ns.MeterDetails.Set("windowStyle", style)
        dots(ns)
        local w = O.world(DUI, ns)
        O.check(O.page(w, "meters", { tabs = { "Details window" } }), known)
    end)
end
test("chat", function()
    local DUI, ns = require("chat_art_world").World({ loaded = S.before })
    ns.Links.SetGlobal("panel.tag", false)      -- the open tab wears its title tag in place of the underline
    return O.world(DUI, ns)
end, { "chat" }, {
    { "^Visibility / ", "Daylight UI's own setting" },
    { "^Appearance / Borders and background / ", "with PinnoUI's windows off, the whispers' beside the chat, and none is open here" },
    { "^Appearance / Tab underline / Underline opacity", "the preview is drawn smaller, its line just under 1 px", 0.989 },
    { "^Appearance / Opacity / Overall", "all of the chat's", all = true }, { "^Appearance / Opacity / Accents", "all its accents'", all = true },
    { "^Appearance / Opacity / Supporting", "the older look's tints, each the alpha that gives its color", 0.117 },
    { "Icon opacity", "ChatIcons.lua gives the icons the value as it is" }, { "Window border opacity", "the older look's; ChatPanel.lua gives the value on" } })
