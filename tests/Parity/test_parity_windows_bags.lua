local stub = require("stub")
local R = require("reach")
local BW = require("bagworld")
local L = require("parts_lists")
local W = require("window_parity")

-- The sample window, a bag, against the live bags (window_parity.lua).

W.test("parity windows: the sample's window and its slots, filled and empty, are the live bags'", function()
    local _, ns = R.load(BW.world(), { bags = true })
    L.ns = ns
    BW.OpenBags()
    L.frame(30)
    local f = DaylightUIBag
    local native = W.native(f)
    R.set(ns, "enabled", true)

    -- The tag behind the title goes by the words' width, which the fake game does not have.

    ns.Links.SetGlobal("panel.tag", false)
    ns.Links.Changed("panel.tag")
    L.frame(30)
    local function slot(bag, id)
        for _, s in ipairs(f.set.Slots()) do
            if s.bag == bag and s.button:GetID() == id then return s.button end
        end
    end
    local lines = {}
    for _, l in ipairs({ f.rule, f.topLine, unpack(f.lines or {}) }) do lines[#lines + 1] = ns.Windows.Overlay(l) or l end
    local body = ns.Windows.Body(f)
    local down = -select(5, body.rule:GetPoint(1)) / ns.Geometry.Px(f, 1)
    local cases = {
        { name = "shell", frame = f, box = body, only = W.of(f, unpack(lines)), part = "shell", state = { band = down } },
        { name = "slot", frame = slot(0, 1), part = "slot", state = { quality = 3 } },
        { name = "empty slot", frame = slot(0, 3), part = "slot", state = {} },
    }

    -- Only the layers a setting still reaches: the windows' own opacity, and what follows Global appearance.

    local layers = {}
    for _, l in ipairs(ns.Style.WINDOW.layers) do
        if ns.Links.Of("windows", l[1] .. "Alpha") then layers[#layers + 1] = l end
    end
    T.eq(#layers, 4, "fixture: background, border, outer line and flat shadow")
    W.check(ns, native, cases, layers, function() L.frame(1) end)
end)
