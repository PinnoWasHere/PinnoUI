local stub = require("stub")
local R = require("reach")
local BW = require("bagworld")
local L = require("parts_lists")
local W = require("window_parity")

-- The sample window's bag slots and category rules against the live bags' (window_parity.lua).

W.test("parity windows: the sample's slots, filled, empty and under the pointer, and its category rules are the live bags'", function()
    local _, ns = R.load(BW.world(), { bags = true })
    L.ns = ns
    DaylightUI:Set("Bags", "view", "categories")
    stub.RunTimers()
    BW.OpenBags()
    L.frame(30)
    local f = DaylightUIBag
    local native = W.native(f)
    R.set(ns, "enabled", true)
    L.frame(30)
    local function slot(bag, id)
        for _, s in ipairs(f.set.Slots()) do
            if s.bag == bag and s.button:GetID() == id then return s.button end
        end
    end
    local rare, hovered, empty = slot(0, 1), slot(0, 4), slot(0, 3)
    hovered:GetScript("OnEnter")(hovered)
    L.frame(30)
    local rule
    for _, h in ipairs(f.headings or {}) do
        if h:IsShown() and not h.folded and ns.Windows.Overlay(h.rule) then rule = h end
    end
    T.truthy(rule, "fixture: a category")
    local over = ns.Windows.Overlay(rule.rule)
    local own = R.vc(over)
    local cases = {
        { name = "slot", frame = rare, part = "slot", state = { quality = 3 } },
        { name = "slot under the pointer", frame = hovered, part = "slot", state = { quality = 2, hot = true } },
        { name = "empty slot", frame = empty, part = "slot", state = {} },
        { name = "category rule", frame = rule, box = over, only = W.just(over), flat = true, part = "bottom",
            state = { key = "groupRule", color = function() return own end } },
    }
    W.check(ns, native, cases, ns.Style.WINDOW.layers, function() L.frame(1) end)
end)
