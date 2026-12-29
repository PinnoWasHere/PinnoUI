local stub = require("stub")
local S = require("surface_parity")

-- The Action bars tab's preview against Daylight UI's live first bar with the same actions on it (D17).

local L = S.class()

L.KNOWN = {
    { name = "bars that touch", said = "Touching bars share a panel", why = "the panel would span bars the preview does not draw; the live bar is compared by itself" },
    { name = "spell costs", said = "no spell costs", why = "a sample's icons stand for no spell" },
    { name = "pressed, lit and faded buttons", said = "at rest", why = "they are the pointer's, the fight's and the fade's" },
}

-- The line at a sweep's edge, which the fake game keeps no note of.
local function edges()
    local W = stub.Widget
    local draw, tint = rawget(W, "SetDrawEdge"), rawget(W, "SetEdgeColor")
    function W:SetDrawEdge(on) self.__edgeOn = on == true end
    function W:SetEdgeColor(...) self.__edgeColor = { ... } end
    table.insert(stub.onReset, function() W.SetDrawEdge, W.SetEdgeColor = draw, tint end)
end

local function edgeOf(btn)
    local cd = btn.cooldown
    if not rawget(cd, "__edgeOn") then return "none" end
    local c = rawget(cd, "__edgeColor") or {}
    return ("%.3f %.3f %.3f %.3f"):format(c[1] or 1, c[2] or 1, c[3] or 1, c[4] or 1)
end

function L.load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, actionbars = true, before = function()
        S.before()
        edges()
        stub.SetUnits({ player = { name = "Me", class = o.class or "DRUID", friend = true } })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    stub.RunTimers()
    local w = S.new(L, { DUI = DUI, ns = ns, AB = stub.actionbars })
    local BP = ns.WorkspaceBarPreview
    local slots = {}
    for i, s in ipairs(BP.SLOTS) do
        slots[i] = { key = s.key, count = s.count, name = s.name, cooldown = s.cooldown, icon = ns.Media.BAR_SAMPLE[i] }
    end
    w.slots = slots
    ns.mod.db.actionbars.enabled = o.on ~= false
    ns.ActionBars.Apply()
    stub.RunTimers()
    return w
end

-- The game's part on the live bar: the actions of its slots.
function L:actions()
    local B = self.AB.Bars
    for i, btn in ipairs(B.buttons.main) do
        local s = self.slots[i]
        local cd = s.cooldown
        stub.slots[btn:GetAttribute("action")] = { texture = s.icon, count = s.count, usable = true, spellID = 100 + i,
            cooldown = cd ~= nil, cdStart = cd and GetTime() - cd[1], cdDuration = cd and cd[2] }
        stub.spellCooldowns[100 + i] = cd and "real" or nil
        btn.HotKey:SetText(s.key)

        -- The template's layers and levels (ActionButtonTemplate.xml), which the fake game leaves out.

        btn.cooldown:SetFrameLevel(btn:GetFrameLevel())
        btn.TextOverlayContainer:SetFrameLevel(500)
        btn.Count:SetParent(btn.TextOverlayContainer)
        btn.HotKey:SetParent(btn.TextOverlayContainer)

        btn.icon:SetDrawLayer("BACKGROUND")
        btn.Name:SetDrawLayer("OVERLAY")
        btn.Count:SetDrawLayer("OVERLAY")

        -- The client shows these only while the button is pressed, checked or under the pointer.

        btn.PushedTexture:Hide()
        btn.CheckedTexture:Hide()
        btn.HighlightTexture:Hide()
    end
end

function L:diff()
    local B, bar = self.AB.Bars, self.ns.WorkspaceBarPreview.Bar()
    self:actions()
    self.AB.Buttons.PaintAll()
    for i, btn in ipairs(B.buttons.main) do
        local s = self.slots[i]
        self.AB.Skin.UpdateKey(btn)
        btn.Count:SetText(s.count or "")
        btn.Name:SetText(s.name or "")
    end
    self:tick(1)

    -- Only the first bar, so no other shares its panel.

    B.PaintBack(B.DEFS[1])
    local holder = B.holders.main
    holder:ClearAllPoints()
    holder:SetPoint("CENTER", UIParent, "CENTER")
    local live = { frames = { holder }, names = { button = B.buttons.main, panel = B.backs.main } }
    local sample = { frames = { bar.holder }, names = { button = bar.buttons, panel = bar.panel } }
    local out = self:compare(live, sample, L.KNOWN)
    for i, s in ipairs(self.slots) do
        local a, b = edgeOf(B.buttons.main[i]), edgeOf(bar.buttons[i])
        if s.cooldown and a ~= b then out[#out + 1] = { name = ("button[%d].cooldown/edge"):format(i), what = "color", live = a, preview = b } end
    end
    return out
end

return L
