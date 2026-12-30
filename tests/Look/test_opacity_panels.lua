local stub = require("stub")
local O = require("opacity_audit")
local M = require("opacity_units")
local S = require("surface_parity")

-- Every opacity of the meters', the threat window's and the chat's pages (opacity_audit.lua; test_opacity_surfaces.lua has the other pages).

local function test(words, load, pages, known, setup, tabs)
    T.test("opacity: " .. words .. ": 100% is full and 0% is none", function()
        local w, rows = load(), {}
        for _, id in ipairs(pages) do
            for _, r in ipairs(O.page(w, id, { setup = setup, tabs = tabs })) do rows[#rows + 1] = r end
        end
        O.check(rows, known)
    end)
end
-- The bars' dots have an opacity of their own on Global appearance, below 100% as it ships.
local function dots(ns) ns.Links.SetGlobal("panel.barDots", 1) end

local FADE = { { "^Visibility / Fade", "the whole part's; Daylight UI's fade takes it as it is" } }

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
    { "^Visibility / ", "Daylight UI's own setting" }, { "^Speech bubbles / ", "at rest with PinnoUI's windows off; measured below" },
    { "^Appearance / Borders and background / ", "with PinnoUI's windows off, the whispers' beside the chat, and none is open here" },
    { "^Appearance / Tab underline / Underline opacity", "the preview is drawn smaller, its line just under 1 px", 0.989 },
    { "^Appearance / Opacity / Overall", "all of the chat's", all = true }, { "^Appearance / Opacity / Accents", "all its accents'", all = true },
    { "^Appearance / Opacity / Supporting", "the older look's tints, each the alpha that gives its color", 0.117 },
    { "Icon opacity", "ChatIcons.lua gives the icons the value as it is" }, { "Window border opacity", "the older look's; ChatPanel.lua gives the value on" } })
test("speech bubbles", function()
    local ns, _, DUI = require("bubble_world").load(S.before)
    return O.world(DUI, ns)
end, { "chat" }, { { "Name tag", "its line is the Outline's, which has an opacity of its own", 1, 0, bent = 0.5 } }, nil, { "Speech bubbles" })
