local stub = require("stub")
local clip = require("chat_clip")
require("former_look").Use()

-- The shared border's top edge is whole (docs/tasks/rail-layered.yaml, corrections round one,
-- finding 8): on a material and on a housing, the two shells every caller draws through, and on
-- the Player's and the Target's bodies, a border px stands on both rows by the top edge at every
-- column from the angle's end to the square end. A piece count alone misses a shortened stroke;
-- these column checks caught one at columns 70 and 150 (from test_render_gaps.lua, 1e29b17).

local function load()
    local _, N = stub.LoadPlugin({ module = true, before = function() stub.SetScreen(5120, 1440, 0.64) end })
    return N
end

-- Whether the border's top line is drawn at px column x on host: a shown border piece of view
-- with alpha over 0 on both rows just above and just below the top edge.
local function lineAt(N, host, view, x)
    local u = N.Geometry.Px(host, 1) * host:GetEffectiveScale()
    local l0, _, t0 = clip.Screen(host)
    local rows = {}
    for key, tex in pairs(view.jk) do
        if key:find("border") and tex:IsShown() and tex:GetAlpha() > 0 then
            local l, r, t, b = clip.Screen(tex)
            if l then
                local pl, pr, pt, pb = (l - l0) / u, (r - l0) / u, (t0 - t) / u, (t0 - b) / u
                for _, y in ipairs({ -0.5, 0.5 }) do
                    if pl <= x + 0.5 and x + 0.5 < pr and pt <= y and y < pb then rows[y] = true end
                end
            end
        end
    end
    return rows[-0.5] == true and rows[0.5] == true
end

-- The columns of a W px wide top run whose angle (cut px, on the right when mirror) ends it: the
-- straight run between the angle's top and the square end, its corners left out.
local function open(N, host, view, W, cut, size, mirror)
    local reach = math.ceil(size) + 1
    local x0, x1 = mirror and reach or math.ceil(cut) + reach, mirror and W - math.ceil(cut) - reach or W - reach
    local out = {}
    for _, x in ipairs({ 70, 150 }) do
        if not lineAt(N, host, view, x) then out[#out + 1] = x end
    end
    for x = x0, x1 do
        if not lineAt(N, host, view, x) then
            out[#out + 1] = x
            break
        end
    end
    return out
end

T.test("border top: a material's and a housing's top edge whole at every column, at border sizes 1.5, 3 and 8, either side", function()
    local N = load()
    local R = N.Render
    local bad = {}
    for _, mirror in ipairs({ false, true }) do
        for _, size in ipairs({ 1.5, 3, 8 }) do
            local bar = CreateFrame("StatusBar", nil, UIParent)
            bar:SetSize(368 / 1.2, 30 / 1.2)
            bar:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -100)
            local m = R.Material(bar)
            R.MaterialPaint(m, { cut = 10, side = mirror and "right" or "left", border = { size = size } })
            for _, x in ipairs(open(N, bar, m.view, 368, 10 * 1.2, size * 1.2, mirror)) do
                bad[#bad + 1] = ("material, border %s, %s: the top line open at column %d"):format(size, mirror and "right" or "left", x)
            end
            local f = CreateFrame("Frame", nil, UIParent)
            f:SetSize(368 / 1.2, 21 / 1.2)
            f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -200)
            local h = R.Housing(f)
            R.HousingPaint(h, { cut = 6, side = mirror and "right" or "left", scale = 1.2,
                border = { color = { 1, 0.5, 0 }, alpha = 1, size = size } })
            for _, x in ipairs(open(N, f, h.view, 368, 6 * 1.2, size * 1.2, mirror)) do
                bad[#bad + 1] = ("housing, border %s, %s: the top line open at column %d"):format(size, mirror and "right" or "left", x)
            end
        end
    end
    T.eq(table.concat(bad, "\n"), "")
end)

T.test("border top: the Player's and the Target's bodies keep their top edge whole at every column", function()
    local bad = {}
    for _, size in ipairs({ 1.5, 3, 8 }) do
        local _, N = stub.LoadPlugin({ module = true, before = function()
            stub.SetUnits({ player = { name = "Pinno", class = "DRUID", isPlayer = true, health = 2624, maxHealth = 3200, pct = 82,
                mana = 500, maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 } })
            stub.SetScreen(5120, 1440, 0.64)
        end })
        N.mod.db.player.enabled = true
        N.Player.Apply()
        N.Player.Set("border.size", size)
        local f = N.Player.Frame()
        local m = f.health.material
        local k = f.material.scale or 1
        for _, x in ipairs(open(N, f.health, m.view, f.px.W, (f.material.cut or 0) * k, size * k, m.mirror)) do
            bad[#bad + 1] = ("the Player's body, border %s: the top line open at column %d"):format(size, x)
        end
    end
    local TW = require("target_world")
    local u0 = TW.mob({ classification = "elite", level = 58 })
    local _, N = TW.load({ target = u0, before = function() stub.SetScreen(5120, 1440, 0.64) end })
    TW.retarget(u0)
    local f = N.Player.Target.Frame()
    local m = f.health.material
    local k = f.material.scale or 1
    for _, x in ipairs(open(N, f.health, m.view, f.px.W, (f.material.cut or 0) * k, f.material.border.size * k, m.mirror)) do
        bad[#bad + 1] = ("the Target's body: the top line open at column %d"):format(x)
    end
    T.eq(table.concat(bad, "\n"), "")
    T.eq(table.concat(stub.errors, "\n"), "")
end)
