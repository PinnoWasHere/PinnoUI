-- The neighbours' frame levels against the health bar (docs/tasks/rail-layered.yaml, corrections
-- round one, finding 4): every frame on the Player or the Target, and on the parts docked to
-- them (the cast bar, the swing timer, the aura rows), that draws something, but the rails, the
-- bars and the body's bloom and shadow, each as "case | its parents' types | rect | regions |
-- level less the health bar's". require("rail_levels") returns the reader and the cases; the
-- same code recorded tests/data/rail_levels_c9de28d.lua on main before the rails were layered.

local stub = require("stub")
local R = require("rail_profiles")
local TW = require("target_world")
local clip = require("chat_clip")

local M = {}

local function under(fr, root)
    local p = fr
    while p do
        if p == root then return true end
        p = p:GetParent()
    end
    return false
end

-- f's lines for case what. The split text's clips (Render.TextSplit, ns given) stand at their
-- text layer's level and hold its strings, so they read as that layer: its split strings count
-- among its regions and the clips are not listed.
function M.read(f, what, ns)
    local H = f.health:GetFrameLevel()
    local clips, moved = {}, {}
    for _, name in ipairs({ "name", "amount", "percent", "classLabel" }) do
        local fs = ns and f.text and f.text[name]
        local st = fs and ns.Render.TextSplitState(fs)
        if st and st.clips then
            for _, c in pairs(st.clips) do clips[c] = true end
            if st.on and fs:IsVisible() then moved[st.home] = (moved[st.home] or 0) + 1 end
        end
    end
    local skip = { f.health, f.power, f.mana }
    for _, rail in ipairs({ f.rail or false }) do
        if rail then
            skip[#skip + 1] = rail.frame
            if rail.housing and rail.housing.under then skip[#skip + 1] = rail.housing.under end
        end
    end
    for _, bar in ipairs({ f.health, f.power }) do
        local m = bar.material
        if m and m.under then skip[#skip + 1] = m.under end
    end
    local out = {}
    for _, fr in ipairs(stub.frames) do
        local lv = fr.GetFrameLevel and fr:GetFrameLevel()
        if lv and fr.IsVisible and fr:IsVisible() then
            local mine = clips[fr] == true
            for _, s in ipairs(skip) do if under(fr, s) then mine = true break end end
            local top, p = fr, fr:GetParent()
            while p and p ~= UIParent do top, p = p, p:GetParent() end
            local name = tostring(rawget(top, "__name") or "")
            if not mine and p == UIParent and name:find("^PenUltimateUI") and name ~= "PenUltimateUIBossHolder" then
                local n = moved[fr] or 0
                for _, r in ipairs({ fr:GetRegions() }) do if r:IsVisible() then n = n + 1 end end
                if n > 0 then
                    local l, r, t, b = clip.Screen(fr)
                    local chain, q = fr:GetObjectType(), fr:GetParent()
                    while q and q ~= UIParent do
                        -- What a frame comes and goes on (Passage.lua) is no layer of the look.
                        if not rawget(q, "stands") then chain = chain .. "<" .. (q == f.frame and "F" or q:GetObjectType()) end
                        q = q:GetParent()
                    end
                    local rect = l and ("%d %d %d %d"):format(math.floor(l + 0.5), math.floor(r + 0.5), math.floor(t + 0.5),
                        math.floor(b + 0.5)) or "-"
                    out[#out + 1] = ("%s | %s %s | %s | %d | %d"):format(what, name, chain, rect, n, lv - H)
                end
            end
        end
    end
    table.sort(out)
    return out
end

-- A Frostbolt shown on the player's cast bar.
local function cast(ns)
    C_Spell.GetSpellCooldown = function() return { isActive = true, isEnabled = true } end
    C_Spell.GetSpellCooldownDuration = function() return stub.Duration(1.5) end
    C_Spell.IsAutoRepeatSpell = function() return false end
    stub.units.player.cast = { name = "Frostbolt", texture = 135846, duration = stub.Duration(1.5), spellID = 116 }
    stub.FireEvent("UNIT_SPELLCAST_START", "player", "Cast-1", 116)
    local Ca = ns.Player.Production.cast
    for _ = 1, 40 do
        local frames = { Ca.holder:GetChildren() }
        if Ca.revealer then frames[#frames + 1] = Ca.revealer end
        for _, child in ipairs(frames) do
            if child.__scripts and child.__scripts.OnUpdate and child:IsVisible() then stub.RunOnUpdate(child, 0.02) end
        end
    end
end

-- The review's settings and the defaults: the cast bar at gap 0, the row split at 0 with the
-- cast's rim at 8, the buffs moved down over the body.
M.PLAYER = {
    { "defaults", {} },
    { "cast gap 0", { ["cast.gap"] = 0 } },
    { "row split 0, cast rim 8", { rowSplit = 0, ["castRim.size"] = 8 } },
    { "buffs at y -32", { ["auras.buffY"] = -32 } },
}

-- Every case's lines, in order, with settings extra (nil: none) set before each case's own.
function M.all(extra)
    local out = {}
    for _, c in ipairs(M.PLAYER) do
        local ns, P, f = R.load({ scale = 0.64 })
        for k, v in pairs(extra or {}) do P.Set(k, v) end
        for k, v in pairs(c[2]) do P.Set(k, v) end
        cast(ns)
        for _, x in ipairs(M.read(f, "player, " .. c[1], ns)) do out[#out + 1] = x end
    end
    for _, c in ipairs({ { "defaults", {} }, { "buffs at y -32", { ["auras.buffY"] = -32 } } }) do
        local u0 = TW.mob({ classification = "rareelite", level = 58 })
        local _, ns = TW.load({ target = u0, before = function() stub.SetScreen(5120, 1440, 0.64) end })
        TW.retarget(u0)
        local inst = ns.Player.Target
        for k, v in pairs(extra or {}) do inst.Set(k, v) end
        for k, v in pairs(c[2]) do inst.Set(k, v) end
        for _, x in ipairs(M.read(inst.Frame(), "target, " .. c[1], ns)) do out[#out + 1] = x end
    end
    return out
end

return M
