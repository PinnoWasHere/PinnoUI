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
test("chat", function()
    local DUI, ns = require("chat_art_world").World({ loaded = S.before })
    ns.Links.SetGlobal("panel.tag", false)      -- the open tab wears its title tag in place of the underline
    return O.world(DUI, ns)
end, { "chat" }, {
    { "^Visibility / ", "Daylight UI's own setting" },
    { "^Appearance / Borders and background / ", "with PenUltimate UI's windows off, the whispers' beside the chat, and none is open here" },
    { "^Appearance / Opacity / Overall", "all of the chat's", all = true }, { "^Appearance / Opacity / Accents", "all its accents'", all = true },
    { "^Appearance / Opacity / Inner lines", "the older look's tints, each the alpha that gives its color", 0.117 },
    { "^Appearance / Typing field / Highlight tint", "how much of the highlight is in the ground's color; no layer of its own" },
    { "Icon opacity", "ChatIcons.lua gives the icons the value as it is" }, { "Window border opacity", "the older look's; ChatPanel.lua gives the value on" } })
