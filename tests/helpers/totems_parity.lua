local stub = require("stub")
local S = require("surface_parity")

-- The Totems page's preview against Daylight UI's live totem timers in PenUltimate UI's housing, with the preview's totems down (D17).

local L = S.class()

L.KNOWN = {
    { name = "the clock", said = "Times stand still", why = "the preview's totems never run out; the live ones are read at the same second" },
    { name = "the timers' place", said = "Place and fading are not shown", why = "the preview has no place on the screen" },
    { name = "the fade", said = "Place and fading are not shown", why = "it is the fight's, the pointer's and the target's; both sides are compared while shown" },
}

local function upvalue(f, name)
    for i = 1, 60 do
        local n, v = debug.getupvalue(f, i)
        if n == name then return v end
        if not n then return nil end
    end
end

-- The game's four timers (TotemFrame.xml TotemButtonTemplate, with its levels, layers and sweep), which Daylight UI's world makes one of.
local function timers()
    local tf, out = _G.TotemFrame, {}
    for slot = 1, 4 do
        local b = slot == 1 and tf:GetChildren() or CreateFrame("Button", nil, tf)
        b:SetSize(37, 37)
        b.slot = slot
        b.Icon = rawget(b, "Icon") or CreateFrame("Frame", nil, b)
        b.Icon:SetSize(22, 22)
        b.Icon:ClearAllPoints()
        b.Icon:SetPoint("CENTER")
        b.Icon:SetFrameLevel(b:GetFrameLevel())
        b.Icon.Texture = rawget(b.Icon, "Texture") or b.Icon:CreateTexture()
        b.Icon.Texture:SetDrawLayer("BACKGROUND", 2)
        b.Icon.Texture:SetAllPoints(b.Icon)
        local cd = CreateFrame("Cooldown", nil, b.Icon)
        cd:SetFrameLevel(b.Icon:GetFrameLevel())
        cd:SetReverse(true)
        function cd:SetSwipeTexture(_, r, g, bl, a) self:SetSwipeColor(r, g, bl, a) end
        function cd:SetTexCoordRange() end
        b.Icon.Cooldown = cd
        b.Border = rawget(b, "Border") or b:CreateTexture()
        b.Duration = rawget(b, "Duration") or b:CreateFontString()
        out[slot] = b
    end
    return out
end

function L.load(o)
    o = o or {}
    local live
    local DUI, ns = stub.LoadPlugin({ module = true, actionbars = true, before = function()
        S.before()
        require("abworld").world()
        live = timers()
        stub.SetUnits({ player = { name = "Me", class = o.class or "SHAMAN", friend = true } })
        stub.SetScreen(o.wide or 2560, 1440, o.scale or 0.64)
    end })
    local TP = ns.WorkspaceTotemsPreview
    local w = S.new(L, { DUI = DUI, ns = ns, AB = stub.actionbars, live = {},

        -- Read before PenUltimate UI follows SkinTimers, which wraps it.

        dressed = upvalue(upvalue(stub.actionbars.Totems.SkinTimers, "skinTotem"), "dressed") })
    for i, t in ipairs(TP.SLOTS) do
        local b = live[t.slot]
        b.Icon.Texture:SetTexture(ns.Media.TOTEM_SAMPLE[ns.Style.TOTEMS.elements[t.slot].key])
        b.layoutIndex = i
        w.live[i] = b
    end
    _G.GetTotemInfo = function(slot)
        for _, t in ipairs(TP.SLOTS) do
            if t.slot == slot then return true, "Totem", GetTime() - (t.dur - t.left), t.dur, "" end
        end
    end
    _G.GetTotemDuration = function(slot)
        for _, t in ipairs(TP.SLOTS) do
            if t.slot == slot then
                return { GetTotalDuration = function() return t.dur end, GetRemainingDuration = function() return t.left end }
            end
        end
    end
    _G.TotemFrame:Show()

    -- Everything that fades is held shown (Daylight UI's own "show all"), with no easing.

    DUI:Set("general", "motion", false)
    DUI.Fade.showAll = true
    ns.mod.db.totems.enabled = o.on ~= false
    if o.look then ns.mod.db.totems.look = o.look end
    ns.Totems.Apply()
    stub.RunTimers()
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
    return w
end

-- The game's part: its update, the clock and the row (HorizontalLayoutMixin, less its padding, which is the timers' place).
function L:game()
    local tf, x = _G.TotemFrame, 0
    for i, t in ipairs(self.ns.WorkspaceTotemsPreview.SLOTS) do
        self.live[i].Icon.Cooldown:SetCooldown(GetTime() - (t.dur - t.left), t.dur)
    end
    tf:GetScript("OnEvent")(tf, "PLAYER_TOTEM_UPDATE")
    self.DUI.Fade.Step()
    for _, b in ipairs(self.live) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", tf, "TOPLEFT", x, 0)
        x = x + b:GetWidth() + tf.spacing
    end
end

function L:diff()
    self:game()
    self:tick(1)
    self:game()

    -- Daylight UI lays a shell that is there already out again with its next change of style, so after a new size its edge
    -- keeps the old thickness until then.

    for _, b in ipairs(self.live) do self.DUI.Style.LayoutShell(self.dressed[b].shell) end
    local ns, tf = self.ns, _G.TotemFrame
    local row = ns.WorkspaceTotemsPreview.Row()
    local dressed = self.dressed
    local function named(list, theirs, ours)
        local out = {}
        for i, b in ipairs(list) do
            local d, h = theirs(i, b), ours[b]
            out[i] = { icon = b.Icon, ring = d.ring, back = d.back, top = d.top, shade = d.shade, time = d.time, shell = d.shell, house = h }
        end
        return out
    end
    local a = { frames = { tf }, names = { timer = named(self.live, function(_, b) return dressed[b] end, ns.Totems.Houses()) } }
    local b = { frames = { row.holder }, names = { timer = named(row.timers, function(i) return row.pieces[i] end, row.houses) } }
    self.sides = { a, b }
    return self:compare(a, b, L.KNOWN)
end

return L
