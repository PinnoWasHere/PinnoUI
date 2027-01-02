local stub = require("stub")
local PW = require("plates_world")
local H = require("hidden_world")
require("former_look").Use()

-- The retail classes: comic art, a color pair and a line color each. Study 058-B's collections have no art for them.

local function size(path)
    local fh = io.open((path:gsub("^Interface\\AddOns\\PenUltimateUI\\", stub.PLUGIN_DIR):gsub("\\", "/")), "rb")
    T.truthy(fh, path)
    local n = fh:seek("end")
    fh:close()
    return n
end

T.test("retail classes: every one has its figure, its eyes and both comic portraits at every size", function()
    local _, ns = PW.load({})
    local M, St = ns.Media, ns.Style
    for _, token in ipairs(M.RETAIL_CLASSES) do
        T.truthy(St.M028.classes[token] and St.EYES.art[token], token)
        for _, dir in ipairs({ M.FIGURES, M.EYES }) do T.truthy(size(dir .. token .. ".tga") > 1024 * 512 * 4, dir .. token) end
        for _, c in ipairs({ "Figure", "Eyes" }) do
            T.eq(size(M.Portrait(c, token)), 18 + 4 * 256 * 256)
            for _, n in ipairs(M.PORTRAIT_ICONS) do T.eq(size(M.PortraitIcon(c, token, n)), 18 + 4 * n * n) end
            for _, n in ipairs(M.ROUND_ICONS) do T.eq(size(M.RoundIcon(c, token, n)), 18 + 4 * n * n) end
        end
    end
end)

T.test("retail classes: a collection without them gives none, so the unit's fallback shows", function()
    local _, ns = PW.load({})
    local M = ns.Media
    for _, c in ipairs({ "ClassInk", "HeavyInk", "CelInk", "Halftone" }) do
        T.isnil(M.Portrait(c, "MONK"), c)
        T.isnil(M.PortraitIcon(c, "MONK", 32), c)
        T.isnil(M.RoundIcon(c, "MONK", 32), c)
    end
end)

T.test("retail classes: where Daylight UI knows them, a hidden one has its own lines and fill", function()
    local DUI, ns = PW.load({ before = H.Colors })
    H.Hide("nameplate1")
    local ids = DUI.Gradients.CLASS_IDS
    ids.MONK, ids.DEMONHUNTER, ids.EVOKER = 10, 12, 13      -- as on retail
    for _, token in ipairs(ns.Media.RETAIL_CLASSES) do
        local c = ns.Style.M028.classes[token][1]
        RAID_CLASS_COLORS[token] = RAID_CLASS_COLORS[token] or { r = c[1], g = c[2], b = c[3] }
    end
    for _, token in ipairs(ns.Media.RETAIL_CLASSES) do
        local p = PW.show("nameplate1", PW.hostilePlayer("Quickblade", token))
        local s, pair = ns.Plates.States()[p], ns.Style.M028.classes[token]
        T.deq(H.Classes(ns, s.tex, "face"), { token }, token)
        local line = H.Line(ns, PW.Outline(s.housing)[1])
        for i = 1, 3 do T.truthy(math.abs(line[i] - pair[1][i]) < 1e-4, token .. " line " .. i) end
        PW.hide("nameplate1")
    end
    T.eq(table.concat(stub.errors, "\n"), "")
end)
