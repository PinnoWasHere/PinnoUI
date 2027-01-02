local stub = require("stub")
local RW = require("retailworld")

-- Retail's world map (Windows/WindowMap.lua). Its pages run against the game's own code in the retail-map journey.

T.test("retail map: PenUltimate UI has no script of its own that runs inside the map's open or close", function()
    local _, ns = stub.LoadPlugin({ module = true, game = "retail", before = function()
        RW.Player({ class = "PALADIN" })
        if not _G.WorldMapFrame then CreateFrame("Frame", "WorldMapFrame", UIParent) end
    end })
    local map = WorldMapFrame
    local function inside()
        return table.concat(stub.AddonScriptsInside(map, { "OnShow", "OnHide", "OnSizeChanged", "OnEnable", "OnDisable" }), ", ")
    end
    ns.WindowMap.Sync()
    ns.WindowMap.Sync()
    T.truthy(#{ map:GetChildren() } > 0, "it is on the map")
    T.eq(inside(), "")
    map:Show()
    map:Hide()
    T.eq(inside(), "")
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)
