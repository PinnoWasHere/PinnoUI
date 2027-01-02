-- PenUltimate UI with every module on beside every Daylight UI module that has a mover, for tests/Settings/test_unlock*.lua.
local stub = require("stub")
local P = require("party_world")
local MODULES = require("profiles_world").MODULES

local W = { MINE = "plugin.PenUltimateUI." }

-- The game's frames Daylight UI has movers for, which the fake game leaves out.
local GAME = { "LossOfControlFrame", "LootFrame", "GroupLootContainer", "AlertFrame", "UIErrorsFrame", "MirrorTimerContainer",
    "UIWidgetTopCenterContainerFrame", "UIWidgetBelowMinimapContainerFrame", "TicketStatusFrame", "ChatAlertFrame" }

function W.Run()
    for _ = 1, 3 do stub.RunTimers() end
end

-- o.off: PenUltimate UI's modules stay as they ship. o.class: a rogue by default, who has combo points.
function W.Load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, chat = true, nameplates = true, buffs = true, actionbars = true,
        tooltip = true, quests = true, qol = true, procs = true, skins = true, before = function()
            require("panelworld").world()
            stub.SetScreen(2560, 1440, 0.64)
            stub.SetUnits({ player = P.Member("Pinno", o.class or "ROGUE", 95) })
            stub.partyOrder = {}
            stub.secure = true
            stub.TEMPLATES.SecureGroupHeaderTemplate = P.Header
            for _, name in ipairs(GAME) do if not _G[name] then CreateFrame("Frame", name, UIParent) end end
        end })
    W.Run()

    -- Every piece Daylight UI can stand on its own has its own mover.

    for path, v in pairs({ ["meter.enabled"] = true, ["meter.detached"] = true, ["xp.detached"] = true, ["threat.enabled"] = true,
            ["threat.at"] = "free", ["databar.enabled"] = true, ["rep.enabled"] = true }) do
        DUI:Set("InfoPanel", path, v)
    end
    for path, v in pairs({ ["playerCastbar.at"] = "free", ["targetCastbar.at"] = "free", ["raid20.ownSpot"] = true, ["raid40.ownSpot"] = true,
            ["player.powerAt"] = "free", ["target.powerAt"] = "free", ["player.portraitAt"] = "free" }) do
        DUI:Set("UnitFrames", path, v)
    end
    W.Run()

    -- Off and on: PenUltimate UI leaves a piece the player switched on in Daylight UI alone until then.

    for _, m in ipairs(MODULES) do ns.Daylight.SetOwn(m .. ".enabled", false) end
    if not o.off then for _, m in ipairs(MODULES) do ns.Daylight.SetOwn(m .. ".enabled", true) end end
    W.Run()
    return DUI, ns
end

function W.Shown(DUI, key)
    local h = DUI.Movers.Handle(key)
    return h ~= nil and h:IsShown()
end

-- The keys whose handles show, in a set and sorted.
function W.Handles(DUI)
    local set, list = {}, {}
    for _, key in ipairs(DUI.Movers.Keys()) do
        if W.Shown(DUI, key) then set[key] = true list[#list + 1] = key end
    end
    table.sort(list)
    return set, list
end

-- The lines f() prints in chat, as one text.
function W.Printed(ns, f)
    local say, out = ns.Say, {}
    ns.Say = function(text) out[#out + 1] = (text:gsub("`", "")) end
    f()
    ns.Say = say
    return table.concat(out, "\n")
end

function W.Done(DUI)
    if DUI.testMode then DUI.SetTestMode(false) end
    if DUI.Movers.unlocked then DUI.Movers.Lock() end
    stub.groupSize = nil
    W.Run()
    T.eq(table.concat(stub.errors, "\n"), "")
end

return W
