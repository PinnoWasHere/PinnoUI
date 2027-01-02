local stub = require("stub")
local W = require("tooltip_world")
local S = require("surface_parity")
local A = require("angled")

-- The Tooltips page's preview against a live tooltip in PenUltimate UI's border (D17). The live plain tooltip is
-- the game's GameTooltip, filled with an item's lines as the game writes them, which Daylight UI then changes; the
-- client's part, placing the lines and sizing the box to them, is played here (client). A Rich card is Daylight
-- UI's whole. The live one stands on a whole px of the screen, where its tags round as the preview's do.

local L = S.class()

L.KNOWN = {
    { name = "the item", said = "sample item", why = "a made-up item; what a tooltip says is the game's" },
}

-- The item as the game writes it, of the same numbers as Daylight UI's sample (RichSample.ITEM).
local LINK = "|cffa335ee|Hitem:99001::::::::60:::::|h[Robe of the Evening Star]|h|r"
local EPIC = { 0.64, 0.21, 0.93 }
local LINES = {
    { "Robe of the Evening Star", nil, EPIC[1], EPIC[2], EPIC[3] }, { "Binds when picked up" }, { "Chest", "Cloth" }, { "89 Armor" },
    { "+22 Intellect" }, { "+14 Stamina" }, { "+12 Spirit" }, { "Durability 100 / 100" },
    { "Equip: Increases damage and healing done by magical spells and effects by up to 23.", nil, 0, 1, 0 },
    { "\"Woven under a falling star.\"", nil, 1, 0.82, 0 },
    { "Sell Price: 2|A:coin-gold:12:12|a 41|A:coin-silver:12:12|a 50|A:coin-copper:12:12|a" },
}

-- The client's data of it: each line's text and kind, and the sell price, whose own line the game adds under it.
local function data()
    local K, out = Enum.TooltipDataLineType or {}, { type = Enum.TooltipDataType.Item, id = 99001, hyperlink = LINK, lines = {} }
    for i, l in ipairs(LINES) do
        local sell = i == #LINES
        out.lines[i] = { leftText = not sell and l[1] or nil, rightText = l[2], lineIndex = sell and i - 1 or i, type = sell and (K.SellPrice or 11) or 0,
            price = sell and 24150 or nil }
    end
    return out
end

local function item()
    _G.INVTYPE_ROBE = "Chest"
    _G.SELL_PRICE = "Sell Price"
    C_Item = C_Item or {}
    C_Item.GetItemQualityColor = function(q) if q == 4 then return EPIC[1], EPIC[2], EPIC[3] end end
    C_Item.GetItemQualityByID = function() return 4 end
    C_Item.GetItemInfo = function() return "Robe of the Evening Star", LINK, 4, 60 end
    C_Item.GetDetailedItemLevelInfo = function() return 60, false, 60 end
    C_Item.GetItemInfoInstant = function() return 99001, "Armor", "Cloth", "INVTYPE_ROBE", "Interface\\Icons\\INV_Chest_Cloth_04", 4, 1 end
end

-- The client's part on a plain tooltip: its lines from the top left, 10 in and 2 apart, a right side at the right
-- edge at least 20 past its left, and the box round them (the preview's own numbers: no source holds the client's).
local function client(tip)

    -- A dressed tooltip's first line has a font of its own, and its lines stand under the top padding (TipTitle.lua).

    local own = W.ns.TipTitle.Of(tip)
    local wide, y, n = 0, 10 + select(4, tip:GetPadding()), tip:NumLines()
    for i = 1, n do
        local l, r = _G["GameTooltipTextLeft" .. i], _G["GameTooltipTextRight" .. i]
        for _, fs in ipairs({ l, r }) do
            if not (own and fs == own.left) then fs:SetFontObject(i == 1 and GameTooltipHeaderText or GameTooltipText) end
            fs:SetDrawLayer("ARTWORK")
            fs:ClearAllPoints()
        end
        l:SetJustifyH("LEFT")
        r:SetJustifyH("RIGHT")
        l:SetPoint("TOPLEFT", tip, "TOPLEFT", 10, -y)
        r:SetPoint("TOPRIGHT", tip, "TOPRIGHT", -10, -y)
        local right = r:GetText()
        wide = math.max(wide, l:GetStringWidth() + (right and right ~= "" and 20 + r:GetStringWidth() or 0))
        y = y + (l:GetStringHeight() or select(2, l:GetFont())) + 2
    end
    local w, h = wide + 20, y - 2 + 10
    function tip:GetWidth() return w end
    function tip:GetHeight() return h end
    tip.__w, tip.__h = w, h
end

-- style: "rich", "simple" or "verysimple".
-- The stub keeps a text's shadow and does not tell it. The client tells it, and PenUltimate UI asks (Render.TextColor).
local function tellShadows()
    local Widget = stub.Widget
    function Widget:GetShadowOffset() return unpack(rawget(self, "__shadowOffset") or { 0, 0 }) end
    function Widget:GetShadowColor() return unpack(rawget(self, "__shadowColor") or { 0, 0, 0, 0 }) end
    table.insert(stub.onReset, function() Widget.GetShadowOffset, Widget.GetShadowColor = nil, nil end)
end

function L.load(style, o)
    o = o or {}
    local DUI, ns, Tip = W.load(style, { before = function()
        S.before()
        tellShadows()
        stub.units.player = { name = "Pinno", class = o.class or "WARRIOR", isPlayer = true }
        stub.SetScreen(5120, 1440, 0.64)
    end })
    item()
    local w = S.new(L, { DUI = DUI, ns = ns, Tip = Tip, style = style })
    ns.mod.db.windows.enabled = true
    ns.mod.db.tooltips.enabled = o.on ~= false
    ns.Windows.Apply()
    ns.Tooltips.Apply()
    stub.RunTimers()
    return w
end

local function line(ring, shell)
    local l = ring and ring.line
    if ring then shell = ring.at end
    if not (l and l:IsShown()) then return "none" end
    local out = {}
    local at = A.Read(l)
    assert(select(2, l:GetPoint(1)) == shell, "parity: the cut's line hangs from its shell")
    for _, k in ipairs({ "low", "high" }) do out[#out + 1] = ("%s %.3f %.3f"):format(k, at[k][1], at[k][2]) end
    local r, g, b, a = l:GetVertexColor()
    out[#out + 1] = ("%.3f thick, %.3f %.3f %.3f %.3f"):format(at.across, r, g, b, a or 1)
    return table.concat(out, "; ")
end

function L:diff()

    -- Daylight UI writes a new font on its texts a frame after the setting, before the player can point at anything.

    stub.RunTimers()
    local T, d = self.Tip, self.ns.WorkspaceTooltipPreview.Last()
    local tip = GameTooltip
    local plain = T.Tooltip.Config().style ~= "rich"
    for i = 1, tip:NumLines() do
        for _, side in ipairs({ "Left", "Right" }) do _G["GameTooltipText" .. side .. i]:Hide() end
    end
    tip.__link = LINK
    W.fill(Enum.TooltipDataType.Item, {}, function()
        for _, l in ipairs(LINES) do tip:AddDoubleLine(l[1], l[2], l[3], l[4], l[5]) end
        for i = 1, tip:NumLines() do
            for _, side in ipairs({ "Left", "Right" }) do _G["GameTooltipText" .. side .. i]:Show() end
        end
    end, data())
    for i = 1, tip:NumLines() do
        for _, side in ipairs({ "Left", "Right" }) do _G["GameTooltipText" .. side .. i]:Show() end
    end

    -- The game shows the health bar for a unit alone.

    GameTooltipStatusBar:Hide()
    tip:SetScale(T.Tooltip.Size())
    tip:ClearAllPoints()
    local px = self.DUI.Pixel.Px(tip, 1)
    tip:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 300 * px, -300 * px)
    local frame, shell = tip, T.Tooltip.Shell(tip)
    if not plain then

        -- Its card built by its own next update, on the scale and spot it stands at.

        T.Rich.Refresh(tip)
        T.Rich.Step(tip)
        local p = T.RichPanel.Get(tip)
        T.RichPanel.Repaint(p)
        for _, tag in ipairs(p.pool.tag) do self.DUI.Style.LayoutShell(self.DUI.Style.GetShell(tag)) end
        frame, shell = p, p.shell
        rawset(p.sweep, "__shown", false)
    else
        client(tip)
        self.DUI.Style.LayoutShell(shell)
    end
    stub.RunTimers()

    -- The end of Daylight UI's fade in.

    tip:SetAlpha(1)
    local rich = not plain
    local live = { frames = { frame }, names = { card = rich and frame or nil, tip = plain and tip or nil, shell = shell, ring = self.ns.Daylight.Tooltips.Own(shell) } }
    local sample = { frames = { d.frame }, names = { card = rich and d.frame or nil, tip = plain and d.frame or nil, shell = d.shell,
        ring = self.ns.Daylight.Tooltips.Own(d.shell) } }
    local out = self:compare(live, sample, L.KNOWN)

    -- The cut's line, which the comparer does not solve: its ends on the shell, thickness and color.

    local a, b = line(live.names.ring, shell), line(sample.names.ring, d.shell)
    if a ~= b then out[#out + 1] = { name = "ring.line", what = "place or color", live = a, preview = b } end
    return out
end

return L
