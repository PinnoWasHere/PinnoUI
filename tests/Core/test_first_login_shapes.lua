local stub = require("stub")
local W = require("import_world")
local F = require("first_login")
local NAME, login, playNow = F.NAME, F.login, F.playNow

-- The setup guide opens on PenUltimate UI's card, and its button brings the whole look, with every piece on the screen and clear of the others.

local SCREENS = { ["16:9"] = { 1920, 1080, 0.71 }, ["21:9"] = { 3440, 1440, 0.64 }, ["32:9"] = { 5120, 1440, 0.64 } }

-- Where every piece with a size is: { key, shown, l, r, b, t } from the middle of the screen.
local function pieces(DUI)
    local M, out = DUI.Movers, {}
    for _, key in ipairs(M.Keys()) do
        local e, at = M.Get(key), DUI.DB.Positions()[key]
        local w, h = M.SizeOf(key)
        if not e.suspended and w > 1 and h > 1 then
            local x, y = at and at[1], at and at[2]
            local point, ax, ay = at and at.at, at and at.ax, at and at.ay
            if not at then point, ax, ay = M.DefaultSpot(key) end
            local sign = M.ANCHOR_SIGN[point]
            if sign then x, y = ax - sign[1] * w / 2, ay - sign[2] * h / 2 end
            if x then
                out[#out + 1] = { key = key, shown = e.frame:IsVisible(), l = x - w / 2, r = x + w / 2, b = y - h / 2, t = y + h / 2 }
            end
        end
    end
    return out
end

-- Pieces that never show together: Daylight UI's own group frames PenUltimate UI's stand in for, the party and a raid, and one
-- raid size at a time (Daylight UI's spots stay as its fit leaves them). The reminders are off, and the welcome line, the notes and K.O.! come and go over the empty middle.
local GROUPS = { "^unitframes%.arena$", "^unitframes%.party$", "^unitframes%.raid", "^plugin%.PenUltimateUI%.party$", "^plugin%.PenUltimateUI%.raid" }
local PASSING = { ["buffs.reminders"] = true, welcome = true, ["combattext.notes"] = true, ["plugin.PenUltimateUI.bossdown"] = true }
local function group(key)
    for _, p in ipairs(GROUPS) do if key:find(p) then return true end end
    return false
end

-- The healers' mana list is PenUltimate UI's or Daylight UI's, both at one spot. The other's empty holder stays shown.
local HEALERS = { ["unitframes.healermana"] = true, ["plugin.PenUltimateUI.healermana"] = true }

-- Bosses and PvP opponents never come together, and Daylight UI's boss frames step aside for PenUltimate UI's.
local PVP_OR_BOSS = { ["unitframes.arena"] = true, ["unitframes.boss"] = true, ["plugin.PenUltimateUI.boss"] = true, ["plugin.PenUltimateUI.arena"] = true }

local function apart(a, b)
    if HEALERS[a.key] and HEALERS[b.key] then return true end
    if a.key:find("^unitframes%.") and group(a.key) or b.key:find("^unitframes%.") and group(b.key) then return true end
    if group(a.key) and (group(b.key) or b.key == "plugin.PenUltimateUI.arena") or group(b.key) and a.key == "plugin.PenUltimateUI.arena" then return true end
    if PVP_OR_BOSS[a.key] and PVP_OR_BOSS[b.key] then return true end
    if PASSING[a.key] and PASSING[b.key] then return true end
    return a.l >= b.r - 1 or b.l >= a.r - 1 or a.b >= b.t - 1 or b.b >= a.t - 1
end

for shape, screen in pairs(SCREENS) do
    T.test("first login at " .. shape .. ": one button brings the PenUltimate UI look, all of it on the screen", function()
        W.screen = screen
        local DUI = login()
        local page = DUI.Installer.pages.welcome
        T.eq(page.picked, "pack:" .. NAME, "PenUltimate UI's card is picked")
        T.truthy(page.go:IsShown(), "with its button")
        local file = playNow(DUI)
        local ns
        DUI, ns = login(file)
        T.eq(DUI.DB.ActiveName(), NAME)
        T.falsy(DUI.InstallerUI.IsShown(), "nothing is asked again")
        for _, k in ipairs({ "player", "target", "party", "raid", "plates", "actionbars", "minimap", "buffs", "windows" }) do
            T.truthy(ns.IsOn(k .. ".enabled"), k .. " is on")
        end
        local player = ns.mod.db.instances.player
        T.eq(ns.Player.Settings()["auras.maxBuffs"], 5, "five buffs over the player frame")
        T.eq(ns.Player.Settings()["auras.buffTimed"], true, "each with a timer, so no mount")
        T.eq(player.inherited, true, "the rest of the frame is set up as ever")
        local w, h = UIParent:GetWidth() / 2 + 1, UIParent:GetHeight() / 2 + 1
        local all = pieces(DUI)
        T.truthy(#all > 30, "the pieces are measured")
        for i, a in ipairs(all) do
            T.truthy(a.l > -w and a.r < w and a.b > -h and a.t < h,
                ("%s is on the screen: %.0f to %.0f, %.0f to %.0f"):format(a.key, a.l, a.r, a.b, a.t))
            for j = i + 1, #all do
                local b = all[j]
                T.truthy(not (a.shown and b.shown) or apart(a, b), a.key .. " is clear of " .. b.key)
            end
        end
        T.eq(#stub.errors, 0, tostring(stub.errors[1]))
        W.screen = nil
    end)
end
