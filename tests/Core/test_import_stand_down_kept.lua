local stub = require("stub")
local W = require("import_world")

-- PenUltimate UI stands down before an import (test_import_stand_down.lua): what review 3 found.

local imports = W.imports

T.test("import (3.1, 3.8): the parts not taken keep the player's own values where PenUltimate UI holds others", function()
    local p = W.shared(function(m, all)
        m.PenUltimateUI.instances.meter_main.rowHeight = 31
        m.InfoPanel.map, m.ActionBars.look = { size = 180 }, { border = 1 }
        all.general.font = "Friz Quadrata TT"
    end)
    local held
    local file = imports(p, { PenUltimateUI = true }, function(DUI, _, brought)
        held = { DUI:Get("InfoPanel", "map.shape"), DUI:Get("UnitFrames", "player.enabled"), DUI:Get("general", "font") }
        brought()
    end)
    T.eq(held[1], "square", "fixture: PenUltimate UI holds Daylight UI's default shape")
    T.eq(held[2], false, "fixture: and its player frame's switch")
    T.truthy(held[3] ~= "Arial Narrow", "fixture: and the font")
    T.eq(W.saved(file, "InfoPanel", "map.shape"), "round")
    T.eq(W.saved(file, "ActionBars", "look.border"), 4)
    T.eq(W.saved(file, "general", "font"), "Arial Narrow")
    T.isnil(W.saved(file, "UnitFrames", "player.enabled"), "Daylight UI's player frame is on, its default")
    T.isnil(W.saved(file, "UnitFrames", "raid.enabled"))
    T.isnil(W.saved(file, "InfoPanel", "meter.enabled"))
    T.eq(W.saved(file, "PenUltimateUI", "instances.meter_main.rowHeight"), 31)
end)

T.test("import (3.2): the profile renamed under its holds, then a player frame imported switched off", function()
    local p = W.shared(function(m) m.UnitFrames.player = { enabled = false } end)
    local function run(D)
        T.truthy(D.Profiles.Rename("Mine", "Ours"), "fixture: renamed")
        W.import(D, p)
    end
    local DUI = W.load(W.file())
    run(DUI)
    local got = W.logout()
    local want = W.without(run)
    T.eq(got.profileData.Ours.modules.UnitFrames.player.enabled, false)
    T.eq(want.profileData.Ours.modules.UnitFrames.player.enabled, false)
end)

T.test("import (3.5, 3.6): an unlock drag and a snap's glide of PenUltimate UI's end before it", function()
    for _, gliding in ipairs({ false, true }) do
        local DUI, ns = W.load(W.file())
        local M, key = DUI.Movers, ns.Layout.MoverKey("player")
        local p = W.shared(function(_, all) all.positions[key] = { 11, 22 } end)
        DUI, ns = W.load(W.file())
        M = DUI.Movers
        SlashCmdList.PENULTIMATEUI("unlock")
        M.OpenEditor(key)
        local h = M.Handle(key)
        h:GetScript("OnDragStart")(h, "LeftButton")
        if gliding then
            h.moving = nil
            h:SetScript("OnUpdate", nil)
            h.glide = {}
        end
        W.import(DUI, p)
        T.falsy(h.moving, "the drag ended")
        T.falsy(h.glide, "the glide ended")
        T.falsy(h:IsShown(), "its handle is away")
        stub.combat = true
        stub.FireEvent("PLAYER_REGEN_DISABLED")
        T.falsy(M.unlocked, "a fight locks the frames")
        stub.combat = false
        stub.FireEvent("PLAYER_REGEN_ENABLED")
        local file = W.same(function(D) W.import(D, p) end)
        T.eq(file.profileData.Mine.positions[key][1], 11)
    end
end)
