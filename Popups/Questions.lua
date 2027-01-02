-- Daylight UI's question box (a name to type, a reload to confirm) and the game's own popups grow out of the button that asked and shrink
-- back into it, as PenUltimate UI's windows do (Moves.lua; Study 085). Daylight UI and the game show and hide them. The game hides its popups in one
-- step, so a copy of what the popup showed shrinks in its place. On with every other box, behind windows.otherOn.

local _, ns = ...
if not ns.ready then return end

local Daylight, Geometry, Moves, Passage, Render, Shells = ns.Daylight, ns.Geometry, ns.Moves, ns.Passage, ns.Render, ns.Shells
local DQ = Daylight.Questions

-- Whether box f wears PenUltimate UI's look now.
local function ours(f)
    local s = Daylight.Shells.Of(f)
    return s ~= nil and Shells.On(s)
end

local function asked(f, lasts)
    if not (ours(f) and Passage.Moves() and DQ.Take(f)) then return end
    Moves.From(f, Moves.Pressed())
    Moves.Grow(f, true, lasts)
end

local function answered(f, lasts)
    if ours(f) and Passage.Moves() and DQ.Take(f) then Moves.Grow(f, false, lasts) end
end

-- == The game's own popups ==

local BUTTONS = { "Button1", "Button2", "Button3", "Button4" }

local copies = setmetatable({}, { __mode = "k" })       -- popup -> { frame, buttons, texts, icons }, the copy that closes in its place
local askers = setmetatable({}, { __mode = "k" })       -- popup -> the button that opened it

local function copyOf(f)
    local c = copies[f]
    if c then return c end
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:EnableMouse(false)
    frame:Hide()
    DQ.Box(frame)
    c = { frame = frame, buttons = {}, texts = {}, icons = {} }
    copies[f] = c
    return c
end

-- Lays region on frame where of lies on popup f, both at one scale. False where of has no place.
local function lay(region, frame, of, f)
    local l, b, w, h = of:GetRect()
    local fl, fb = f:GetRect()
    if not (Geometry.Readable(l) and Geometry.Readable(b) and Geometry.Readable(w) and Geometry.Readable(h) and Geometry.Readable(fl)) then return false end
    local k = of:GetEffectiveScale() / f:GetEffectiveScale()
    region:ClearAllPoints()
    region:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", l * k - fl, b * k - fb)
    region:SetSize(w * k, h * k)
    return true, k
end

local function nextOf(list, n, make)
    list[n] = list[n] or make()
    return list[n]
end

local function copyText(c, n, fs, f)
    local t = nextOf(c.texts, n, function() return Render.Text(c.frame) end)
    local ok, k = lay(t, c.frame, fs, f)
    if ok then
        local file, size, flags = fs:GetFont()
        Render.Face(t, file, size * k, flags)
        Render.TextColor(t, { fs:GetTextColor() }, (select(4, fs:GetTextColor())))
        t:SetShadowColor(fs:GetShadowColor())
        t:SetShadowOffset(fs:GetShadowOffset())
        t:SetJustifyH(fs:GetJustifyH())
        t:SetJustifyV(fs:GetJustifyV())
        t:SetText(fs:GetText())
    end
    t:SetShown(ok)
end

local function copyIcon(c, n, icon, f)
    local t = nextOf(c.icons, n, function() return Render.Area(c.frame) end)
    local ok = lay(t, c.frame, icon, f)
    if ok then
        local atlas = icon:GetAtlas()
        if atlas then t:SetAtlas(atlas) else t:SetTexture(icon:GetTexture()) end
        t:SetTexCoord(icon:GetTexCoord())
        Render.Paint(t, { icon:GetVertexColor() }, (select(4, icon:GetVertexColor())))
    end
    t:SetShown(ok)
end

local function copyButton(c, n, b, f)
    local t = nextOf(c.buttons, n, function() return DQ.Button(c.frame) end)
    local ok = lay(t, c.frame, b, f)
    if ok then
        t:SetText(b:GetText())
        t:SetEnabled(b:IsEnabled())
    end
    t:SetShown(ok)
end

-- Draws on copy c what popup f, just hidden, showed: its words, its buttons, its warning icon and the item it asks about.
local function draw(c, f)
    local texts, buttons, icons = 0, 0, 0
    local isButton = {}
    local function button(b)
        if not b then return end
        isButton[b] = true
        if not b:IsShown() then return end
        buttons = buttons + 1
        copyButton(c, buttons, b, f)
    end
    for _, key in ipairs(BUTTONS) do button(f.ButtonContainer and f.ButtonContainer[key]) end
    button(f.ExtraButton)
    local function words(frame, depth)
        for _, r in ipairs({ frame:GetRegions() }) do
            if r:IsObjectType("FontString") and r:IsShown() and r:GetFont() then
                texts = texts + 1
                copyText(c, texts, r, f)
            end
        end
        if depth == 0 then return end
        for _, k in ipairs({ frame:GetChildren() }) do if k:IsShown() and not isButton[k] and not k:IsForbidden() then words(k, depth - 1) end end
    end
    words(f, 3)
    local item = f.ItemFrame and f.ItemFrame:IsShown() and f.ItemFrame.Item
    for _, icon in ipairs({ f.AlertIcon or false, item and item.icon or false }) do
        if icon and icon:IsShown() then
            icons = icons + 1
            copyIcon(c, icons, icon, f)
        end
    end
    for list, n in pairs({ [c.texts] = texts, [c.buttons] = buttons, [c.icons] = icons }) do
        for i = n + 1, #list do list[i]:Hide() end
    end
end

local function popped(f)
    if not (ours(f) and Passage.Moves()) then return end
    askers[f] = Moves.Pressed() or false
    copyOf(f)
    Moves.From(f, askers[f] or nil, true)
    Moves.Grow(f, true)
end

-- The game has hidden popup f. Returns whether its copy goes in its place.
local function gone(f)
    local c = copies[f]
    if not (c and ours(f) and Passage.Moves()) then return false end
    Passage.Settle(f)
    local l, b, w, h = f:GetRect()
    if not (Geometry.Readable(l) and Geometry.Readable(b) and Geometry.Readable(w) and Geometry.Readable(h)) then return false end
    local frame = c.frame
    Passage.End(frame)
    frame:SetScale(f:GetEffectiveScale() / UIParent:GetEffectiveScale())
    frame:SetFrameStrata(f:GetFrameStrata())
    frame:SetFrameLevel(f:GetFrameLevel())
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b)
    frame:SetSize(w, h)
    if not Daylight.Run(draw, c, f) then return false end
    frame:Show()
    Moves.From(frame, askers[f] or nil)
    Moves.Frame(frame, false)
    return true
end

ns.me.On("Login", function()
    if DQ.Available() then
        DQ.Watch(asked, answered)
        DQ.WatchGone(gone)
    end
    DQ.WatchGame(popped)
end)
