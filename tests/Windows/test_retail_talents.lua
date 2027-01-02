local stub = require("stub")
local R = require("reach")
local TW = require("talentworld")
local BW = require("bookworld")
local L = require("parts_lists")
require("former_look").Use()

-- Retail's talent trees in PenUltimate UI's look: a choice between two talents, and the rank of a talent of one point.

local function open()
    local world = TW.world({ blank = true })
    local DUI, ns = R.load(function()
        world()
        rawset(_G, "GetRuneCooldown", rawget(_G, "GetRuneCooldown") or function() return 0, 10, true end)
        DaylightUIDB = { profileData = { ["DPS/Tank"] = { modules = { Book = { enabled = true } } } } }
    end, { game = "retail" })
    L.ns = ns
    R.set(ns, "enabled", true)
    BW.Open(BW.TALENTS)
    L.frame(30)
    return DUI, ns, stub.book.Window.frame.pages.talents
end

local function each(page, f)
    for _, box in ipairs(page.trees) do
        for _, b in ipairs(box.tiles) do
            if box:IsShown() and b:IsShown() and b.node then f(b) end
        end
    end
end

-- The four corners' x of texture t, from its panel's left.
local function xs(t)
    local w, out = t:GetWidth(), {}
    for i = 1, 4 do out[i] = (i > 2 and w or 0) + t.__vertexOffsets[i][1] end
    return out
end

T.test("retail talents: a choice's two icons share one panel, at every paint, and go back", function()
    local _, ns, page = open()
    local n = 0
    local function check(b)
        local o = ns.Windows.Kit.Trees.Tile(b)
        local _, on = b.half:GetPoint(1)
        local a, z = xs(b.icon), xs(b.half)
        local wide = o.box:GetWidth() + 1e-6
        T.eq(on, o.box, "the second icon lies on the panel")
        T.falsy(b.edge:IsShown(), "Daylight UI's line round the front icon is gone")
        T.truthy(a[3] < z[1] and a[4] < z[2], "the two do not overlap")
        for i = 1, 4 do T.truthy(a[i] >= -1e-6 and z[i] <= wide, "inside the panel") end
    end
    each(page, function(b)
        if not (b.choice and b.choice:IsShown() and b.half:IsShown()) then return end
        n = n + 1
        check(b)
        stub.book.Talents.PaintTile(b)
        check(b)
    end)
    T.truthy(n > 0, "fixture: a choice not made yet")
    R.set(ns, "enabled", false)
    L.frame(30)
    each(page, function(b)
        if b.half and b.half:IsShown() then
            local _, on = b.half:GetPoint(1)
            T.eq(on, b, "the second icon is back on Daylight UI's tile")
            T.eq(b.half.__vertexOffsets[3][1], 0, "with its own corners")
            T.truthy(b.edge:IsShown(), "and its line")
        end
    end)
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)

T.test("retail talents: a talent of one point shows no rank until it is bought", function()
    local _, _, page = open()
    local seen = {}
    each(page, function(b)
        local one = b.node.max == 1
        seen[one] = true
        T.eq(b.badge:IsShown(), not one or b.node.bought > 0, b.node.name)
    end)
    T.truthy(seen[true] and seen[false], "fixture: talents of one point and of more")
end)

T.test("retail talents: a rank has room on its plate at its widest, however wide its letters are", function()
    local was = stub.measure
    for _, per in ipairs({ 4, 9 }) do
        stub.measure = function(fs) return #(fs.__text or "") * per end
        local _, ns, page = open()
        local S, C = ns.Style.TALENT.plate, ns.Style.COMIC
        each(page, function(b)
            stub.book.Talents.PaintTile(b)
            local o = ns.Windows.Kit.Trees.Tile(b)
            local unit = ns.Geometry.Px(b, 1)
            local words = #(b.node.max == 1 and "0" or "0/" .. b.node.max) * per / unit
            local clear = (o.PW - words - o.PH * C.button.lean) / 2 - S.line * o.k
            T.truthy(clear >= S.room * o.k - 1e-6, b.node.name .. ": clear of both ends, " .. clear)
            T.near(b.badge:GetWidth() / unit, o.PW, 0.01, "the badge is as wide")
        end)
    end
    stub.measure = was
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)

T.test("retail talents: a straight link has no pieces for a bend, and shows nothing of Daylight UI's", function()
    local _, ns, page = open()
    local n = 0
    for _, box in ipairs(page.trees) do
        for _, a in ipairs(box:IsShown() and box.links or {}) do
            local o = ns.Windows.Kit.Trees.Link(a)
            n = n + 1
            T.truthy(a.line and o[1].ink:IsShown(), "a straight link is drawn")
            T.isnil(o[2], "with one side")
            for _, list in ipairs({ { a.line, a.light, a.glow, a.head, a.bloom }, a.segs, a.lit, a.halo, a.motes }) do
                for _, t in ipairs(list) do
                    local file = t:GetTexture()
                    T.truthy(not t:IsShown() or file == nil or file == ns.Media.COMIC.clear, "none of Daylight UI's own line")
                end
            end
        end
    end
    T.truthy(n > 0, "fixture: links")
end)
