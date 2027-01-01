local stub = require("stub")

-- A preview's parts all lay out at one scale, and none of the previews this task fixed (D15,
-- 2026-12-31: Target of target, Focus, PvP frames, Party, Raid) sits shrunk in a window that has
-- the room for it. Reproduces the owner's own window (1156 x 1025) and UI scale (0.64).

local function player()
    return { name = "Pinno", class = "DRUID", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, mana = 300,
        maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

local LIVE = {
    targettarget = { name = "Livetot", class = "WARRIOR", isPlayer = true, health = 100, maxHealth = 1000, pct = 10,
        power = 5, maxPower = 100, powerType = 1, powerToken = "RAGE", level = 12, reaction = 2, guid = "Player-1-0000LIVE1" },
    focus = { name = "Livefocus", class = "ROGUE", isPlayer = true, health = 100, maxHealth = 1000, pct = 10,
        power = 5, maxPower = 100, powerType = 3, powerToken = "ENERGY", level = 12, reaction = 2, guid = "Player-1-0000LIVE2" },
    pet = { name = "Livepet", isPlayer = false, health = 100, maxHealth = 1000, pct = 10, power = 5, maxPower = 100,
        powerType = 2, powerToken = "FOCUS", level = 12, reaction = 5, guid = "Pet-0-1-1-1-1-0000LIVEPET" },
}
local INSTANCE = { targettarget = "TargetTarget", focus = "Focus", pet = "Pet" }

local function load()
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player() })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    stub.FireEvent("PLAYER_LOGIN")
    ns.mod.db.player.enabled = true
    ns.mod.db.target.enabled = true
    ns.mod.db.portraits.enabled = true
    ns.Player.Apply()
    stub.units.target = { name = "Dark Iron Sapper", isPlayer = false, health = 64, maxHealth = 100, pct = 64,
        level = 58, reaction = 2, guid = "Creature-0-1-1-1-1-0000SAPPER" }
    ns.Player.Target.Apply()
    for m, fx in pairs(LIVE) do
        stub.units[m] = fx
        ns.mod.db[m] = ns.mod.db[m] or {}
        ns.mod.db[m].enabled = true
        ns.Player[INSTANCE[m]].Apply()
    end
    ns.mod.db.instances = ns.mod.db.instances or {}
    ns.mod.db.instances.workspace = { w = 1156, h = 1025 }
    stub.RunTimers()
    return DUI, ns
end

-- Every numeric piece of a stage's scale log ("1:1.25:1:"), none empty, matches the first: the
-- parts all lay out at one scale (WorkspacePreview.lua's s.Part divides every mover's scale by
-- the first's, so this fails only when a mover is read at the wrong scale).
local function onePartScale(scales, label)
    T.truthy(type(scales) == "string" and #scales > 0, label .. ": has a scale log")
    local first
    for piece in scales:gmatch("[^:]+") do
        local v = tonumber(piece)
        T.truthy(v, label .. ": " .. tostring(piece) .. " is a number")
        first = first or v
        T.near(v, first, 1e-6, label .. ": " .. tostring(piece) .. " shares the first part's scale " .. tostring(first))
    end
end

T.test("frame sizes: every preview draws shown; Target of target and Pet share one scale across their parts", function()
    local _, ns = load()
    for _, page in ipairs({ "target", "focus", "targettarget", "pet", "arena" }) do
        ns.Workspace.Open(page)
        for _ = 1, 8 do stub.RunTimers() end
        local p = ns.Workspace.PreviewOf().instance()
        T.truthy(p and p.Frame() and p.Frame().frame:IsShown(), page .. ": a preview is shown")

        -- Focus and PvP frames (WorkspaceSecondary.lua) have no movers of their own: the whole
        -- preview draws at the world's scale alone, so there is only one scale to begin with.

        if p.stage and p.stage.scales then onePartScale(p.stage.scales, page) end
    end
end)

T.test("frame sizes: a kept Party preview redraws at its new size when UI scale changes", function()
    local _, ns = load()
    ns.Workspace.Open("party")
    for _ = 1, 8 do stub.RunTimers() end
    local function tileW() return ns.Workspace.PreviewOf().group.Subject().Frame().frame:GetWidth() end
    local w0 = tileW()

    -- The tile's own geometry (px per UI unit) follows a UI scale change, even while kept.

    stub.SetScreen(5120, 1440, 0.5)
    stub.FireEvent("UI_SCALE_CHANGED")
    for _ = 1, 8 do stub.RunTimers() end
    local w1 = tileW()
    T.truthy(w1 ~= w0, ("party: a UI scale change redraws the tile at its new size (%.4f -> %.4f)"):format(w0, w1))
    ns.Workspace.Close()
end)

T.test("frame sizes: a kept Party preview's box follows the window when it grows", function()
    local _, ns = load()
    ns.Workspace.Open("party")
    for _ = 1, 8 do stub.RunTimers() end
    local win = ns.Workspace.Window()
    local box0 = win.world.box
    local w0, h0 = box0.w, box0.h

    -- Party stays at native size (D15: the "Kicked by X" label isn't measured into the fit
    -- yet), so a bigger window never raises its scale past 1. What must still follow a bigger
    -- window is the box it is kept inside: a kept preview is never left centered in the box
    -- it had before the window grew.

    ns.mod.db.instances.workspace.w, ns.mod.db.instances.workspace.h = 4000, 3000
    ns.Workspace.Layout()
    for _ = 1, 8 do stub.RunTimers() end
    local box1 = win.world.box
    T.truthy(box1.w > w0 + 1e-6 or box1.h > h0 + 1e-6,
        ("party: the kept preview's box grows with the window (%dx%d -> %dx%d)"):format(w0, h0, box1.w, box1.h))
    ns.Workspace.Close()
end)

T.test("frame sizes: none of them sits shrunk below native in a window that has the room", function()
    local _, ns = load()
    for _, page in ipairs({ "target", "focus", "targettarget", "pet", "arena", "party", "raid" }) do
        ns.Workspace.Open(page)
        for _ = 1, 8 do stub.RunTimers() end
        local win = ns.Workspace.Window()
        T.truthy(win.specimen:GetScale() >= 1 - 1e-6, ("%s: drawn at %.3f, not shrunk below native"):format(page, win.specimen:GetScale()))
        ns.Workspace.Close()
    end
end)
