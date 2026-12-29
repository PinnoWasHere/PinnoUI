local M = require("preview_isolation")
local I = require("isolation")
local stub = require("stub")

-- Nothing a surface preview follows outlives the Settings window (preview_isolation.lua).

local role = "DAMAGER"
M.closed({ "plates", "Body", function() return require("plates_parity").load({ class = "ROGUE", module = true, points = true }) end, cold = true,
    change = function()
        role = role == "TANK" and "DAMAGER" or "TANK"
        UnitGroupRolesAssigned = function() return role end
        stub.FireEvent("PLAYER_ROLES_ASSIGNED")
    end })
M.closed({ "buffs", "General", function() return require("buffs_parity").load({ module = true }) end,
    change = function(w)
        w.BL.Fire("CATEGORIES_CHANGED")
        w.DUI.AuraLists.Changed()
    end })
M.closed({ "minimap", "General", function() return require("minimap_parity").load() end,
    change = function() stub.infopanel.Panel.Layout(stub.infopanel.module.db) end })

T.test("preview isolation: a nameplate preview's bars are on Daylight UI's list of animated ones only with an animation", function()
    local w = require("plates_parity").load({ class = "ROGUE", module = true })
    w:open("plates", "Body")
    local world = { [w.ns.Workspace.Window().world.frame] = true }
    local function listed()
        local n = 0
        for path, c in pairs(I.Holding(world)) do if path:find("^worn", 1, true) or path:find("^byFill", 1, true) then n = n + c end end
        return n
    end
    T.eq(listed(), 0, "with none picked")
    w.DUI:Set("Nameplates", "barFx.health.style", "flow")
    w:tick(2)
    T.truthy(listed() > 0, "with one")
end)
