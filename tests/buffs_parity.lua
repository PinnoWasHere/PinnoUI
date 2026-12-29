local stub = require("stub")
local H = require("pu_harness")
local S = require("surface_parity")
local Client = require("aura_client")

-- The Buffs page's preview against Daylight UI's live bars with the same auras on the player (D17). The client's
-- part on the live bars is aura_client.lua's, from Blizzard's source.

local L = S.class()

L.KNOWN = {
    { name = "running times", said = "Times stand still", why = "a time that ran would leave the sample's look with it" },
    { name = "where the bars stand", said = "places are not shown", why = "each bar has a mover of its own; each is compared by itself" },
}

-- o.before(DUI): Daylight UI's settings before the page opens.
function L.load(o)
    o = o or {}
    local undo
    local DUI, ns = stub.LoadPlugin({ buffs = true, module = o.module, before = function()
        undo = Client.Install()
        S.before()
        table.insert(stub.onReset, undo)
        CreateFrame("Frame", "BuffFrame", UIParent)
        CreateFrame("Frame", "DebuffFrame", UIParent)
        stub.SetUnits({ player = { name = "Me", class = "PRIEST" } })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    stub.RunTimers()
    local BL = stub.buffs
    local w = S.new(L, { DUI = DUI, ns = ns, BL = BL, auras = {} })
    ns.mod.db.buffs.enabled = o.on ~= false
    ns.Buffs.Apply()
    stub.RunTimers()

    -- The auras on the player: the test's own copy. Daylight UI has seen each before, so it knows their names.

    for _, list in ipairs({ ns.WorkspaceBuffsPreview.BUFFS, ns.WorkspaceBuffsPreview.DEBUFFS }) do
        local harmful = list == ns.WorkspaceBuffsPreview.DEBUFFS
        for i, a in ipairs(list) do
            w.auras[#w.auras + 1] = { id = i + (harmful and 100 or 0), spellId = a.id, name = a.name, icon = a.icon, left = a.left,
                dur = a.dur, count = a.count, dispel = a.dispel, harmful = harmful, boss = a.boss, iCanDispel = a.cure, mine = true }
            if not harmful then BL.DB.spells[a.id] = a.name end
        end
    end
    BL.Fire("SPELLS_CHANGED")
    stub.RunTimers()

    -- A weapon slot with no enchant shows no button (Blizzard_AuraContainerEnchantments.lua).

    for _, e in pairs(BL.Bar.frame.__enchants) do if e.button then e.button:Hide() end end
    BL.Bar.frame.__sized, BL.DebuffBar.frame.__sized = true, true
    for _, bar in ipairs({ BL.Bar, BL.DebuffBar }) do
        bar.holder:ClearAllPoints()
        bar.holder:SetPoint("CENTER", UIParent, "CENTER")
    end
    if o.before then o.before(DUI) end
    return w
end

local function named(frame, bar, list)
    local out = {}
    for i, btn in ipairs(list) do out[i] = btn end
    return { bar = frame, buttons = out, background = bar.background }
end

function L:diff()
    local out, ns = {}, self.ns
    stub.RunTimers()
    Client.Update({ player = { auras = self.auras, canAssist = true } })
    for _, scope in ipairs({ "buff", "debuff" }) do
        local bar = scope == "buff" and self.BL.Bar or self.BL.DebuffBar
        local v = ns.WorkspaceBuffsPreview.Views()[scope]

        -- Daylight UI counts a category shown as one icon again on the aura event that brought it.

        if scope == "buff" then
            bar.freshEntries = {}
            for i, a in ipairs(self.auras) do
                if not a.harmful then bar.freshEntries[i] = { kind = "aura", spellId = a.spellId, name = a.name, timed = true, expirationTime = a.left, index = i } end
            end
            bar.membersCache = nil
            bar:RefreshCounts()
        end
        local live = { frames = { bar.frame }, names = named(bar.frame, bar, Client.Placed(bar.frame)) }
        local sample = { frames = { v.frame }, names = named(v.frame, v.bar, v.placed) }
        for _, d in ipairs(self:compare(live, sample, L.KNOWN, scope .. " ")) do out[#out + 1] = d end
    end
    return out
end

return L
