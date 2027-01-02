local stub = require("stub")
local S = require("surface_parity")
local P = require("parity")

-- The Minimap page's preview against the live map's border, shadow and strip (D17), on Daylight UI's info panel
-- with the values its sample texts show given to the game.

local L = S.class()

L.KNOWN = {
    { name = "the map itself", said = "stills and", why = "the game has one minimap and draws it in one place; both sides leave it out" },
    { name = "the meter", said = "stills and", why = "Daylight UI's own; its room between the map and the strip is compared by where the strip stands" },
    { name = "the quest list and the panel's place", said = "quest list and panel place not shown", why = "the quest list is Daylight UI's own window and the panel stands where its mover is" },
    { name = "the texts' values", said = "sample texts", why = "Daylight UI's own sample values; the live strip is given the same" },
}

L.TEXTS = { "location", "coords", "clock", "fps" }

-- The test's own copy of the values, for Daylight UI's live texts: what each of its readers answers.
function L.values()
    local DT = stub.infopanel.DataTexts
    local stats = { crit = "21.4%", rcrit = "21.4%", scrit = "21.4%", ap = "612", rap = "612", sp = "184", hit = "6%" }
    local volumes = { music = 0.3 }
    for name, f in pairs({
        ReadMoney = function() return 1234567 end, ReadDurability = function() return 18, {} end, ReadBags = function() return 3, 80, {} end,
        ReadFriends = function() return 4 end, ReadGuild = function() return 17 end, ReadSystem = function() return 120, 38 end,
        ReadClock = function() return 20, 45, 30 end, ReadXP = function() return 64 end, ReadXPAmounts = function() return 768, 1200 end,
        ReadXPRate = function() return 14100, 16920, 7050, 1800 end, ReadLocation = function() return "Elwynn Forest" end,
        ReadCoords = function() return 45.2, 61.8 end, InFight = function() return false end, SoundOn = function() return true end,
        Volume = function(key) return volumes[key] or 0.8 end, ReadItemLevel = function() return 62, 64 end,
        ReadPlayed = function() return 1234567, 45678 end, ReadHearth = function() return "Goldshire", 754, true end,
        ReadProfessions = function() return { { name = "Tailoring", rank = 245, max = 300, primary = true },
            { name = "Enchanting", rank = 230, max = 300, primary = true } } end,
        ReadStat = function(_, id) return stats[id] end, ReadShards = function() return 8 end, ReadSoulBag = function() return 28, 6 end,
        ReadAmmo = function() return 140 end, ReadSpeed = function() return { now = 100, run = 100 } end, ReadSets = function() return {}, nil end,
    }) do
        assert(type(DT[name]) == "function", "parity: Daylight UI's texts have no reader " .. name)
        DT[name] = f
    end
    _G.GetFramerate = function() return 120 end
    _G.GetMinimapZoneText = function() return "Elwynn Forest" end
    stub.infopanel.Minimap.ReadCoords = DT.ReadCoords
end

-- Picks text name for slot i by Daylight UI's own menu on the live slot (Shift+right-click).
function L:pick(i, name)
    local W, open, choose = self.DUI.Widgets, self.DUI.Widgets.OpenMenu, nil
    W.OpenMenu = function(_, _, _, _, set) choose = set end
    local s = self.ns.Minimap.Slots()[i]
    s.pick(s)
    W.OpenMenu = open
    choose(name)
end

-- The game's own setting that turns the map with the player, told as the game does.
function L:rotate(on)
    self:answer("GetCVarBool", function(name) return name == "rotateMinimap" and on end)
    stub.FireEvent("CVAR_UPDATE", "rotateMinimap", on and "1" or "0")
end

function L.load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, before = function()
        S.before()
        require("panelworld").world()
        stub.SetUnits({ player = { name = "Me", class = o.class or "SHAMAN", friend = true } })
        stub.SetScreen(5120, 1440, 0.64)
        _G.GetCVarBool = function() return false end
    end })
    stub.RunTimers()
    _G.MinimapCluster.IndicatorFrame.MailFrame:Show()         -- mail waits, as the preview shows it
    stub.RunTimers()
    L.values()
    if o.before then o.before(DUI, ns) end
    local w = S.new(L, { DUI = DUI, ns = ns })

    -- PenUltimate UI's own meter takes Daylight UI's out; here it is off, so Daylight UI's is there to dock.

    ns.mod.db.meter.enabled = false
    ns.Meter.Apply()
    stub.RunTimers()
    ns.mod.db.minimap.enabled = o.on ~= false
    ns.Minimap.Apply()
    stub.RunTimers()
    return w
end

-- A housing's shadow hangs beside it, on a frame of its own.
local function parts(f) return { f.ring, f.shade, f.strip, f.mail, f.shade.housing.under, f.strip.housing.under } end

function L:diff()
    local MM = self.ns.Minimap
    local set, map, _, texts = self.ns.WorkspaceMinimapPreview.Set()
    local mm, f = _G.Minimap, MM.Frames()

    -- The client lays the map out at its held size at the panel's scale, and with it the border, the shadow and
    -- the strip, each told of its size.

    local rect = P.Solver()
    if not rect(mm) then
        mm:ClearAllPoints()
        mm:SetPoint("CENTER", UIParent, "CENTER")
        rect = P.Solver()
    end
    for _, key in ipairs({ "ring", "shade", "strip" }) do
        local p = f[key]
        local r = rect(p)
        p.__w = (r[2] - r[1]) / p:GetEffectiveScale()
        if key ~= "strip" then p.__h = (r[3] - r[4]) / p:GetEffectiveScale() end
        local run = p:GetScript("OnSizeChanged")
        if run then run(p, p:GetWidth(), p:GetHeight()) end
    end
    stub.RunTimers()
    self:tick(1)

    -- The clock, the framerate, the coordinates and the zone's name are written again at their next tick or event.

    local M = stub.infopanel.Minimap
    for _, key in ipairs({ "UpdateClock", "UpdateFps", "UpdateCoords", "UpdateLocation" }) do M[key]() end

    -- Daylight UI draws a text again at its next event or tick, which are taken to have come.

    local DT = stub.infopanel.DataTexts
    for name in pairs(DT.TEXTS) do DT.Redraw(name) end

    -- A text that changed lights up a moment and a new zone's name rises, which is motion.

    local moved = MM.Slots()
    moved[#moved + 1] = M.location
    for _, s in ipairs(moved) do
        for _, g in ipairs({ s:GetChildren() }) do
            if g:GetObjectType() == "AnimationGroup" then g:Stop() end
        end
    end
    local live = { frames = parts(f), names = { ring = f.ring, shade = f.shade, strip = f.strip, mail = f.mail,
        shadow = { f.shade.housing.under, f.strip.housing.under }, slot = MM.Slots() } }
    local sample = { frames = parts(set), names = { ring = set.ring, shade = set.shade, strip = set.strip, mail = set.mail,
        shadow = { set.shade.housing.under, set.strip.housing.under } } }
    local slots = {}
    for _, c in ipairs({ set.strip:GetChildren() }) do
        if type(rawget(c, "text")) == "table" and c:IsShown() then slots[#slots + 1] = c end
    end
    sample.names.slot = slots

    -- Daylight UI's texts on the map, compared by where they stand from the ring's corner.

    for _, key in ipairs(L.TEXTS) do
        live.frames[#live.frames + 1], live.names[key] = M[key], M[key]
        sample.frames[#sample.frames + 1], sample.names[key] = texts[key], texts[key]
    end
    self.live = live
    return self:compare(live, sample, L.KNOWN)
end

return L
