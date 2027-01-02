-- Daylight UI's separate reputation bar in the experience bar's look. Daylight UI keeps the bar: its place, size, texts, fade and tooltip
-- are its own settings. PenUltimate UI hides what it draws in it and draws a face of the experience bar's (XPBar.NewFace) there, with that bar's
-- settings and in the standing's color. A bar set upright, and a reputation the client keeps to itself, stay Daylight UI's.

local _, ns = ...
if not ns.ready then return end

local Daylight, Geometry, XPBar, Construct, Layout = ns.Daylight, ns.Geometry, ns.XPBar, ns.Construct, ns.Layout
local DR = Daylight.RepBar

local RepBar = {}
ns.RepBar = RepBar

local face                                          -- XPBar.NewFace on Daylight UI's bar, with fx, motion, last, colors and st
local on = false                                    -- it is drawn and Daylight UI's own is hidden
local hiding = false

local function clock() return GetTime() * 1000 end

local function wanted() return ns.IsOn("enabled") and XPBar.StoodIn() and DR.Available() end

function RepBar.On() return on end
function RepBar.Face() return face end

-- Daylight UI's own pieces out of sight, also as it fades them in.
local function hide(r)
    hiding = true
    r:SetAlpha(on and 0 or 1)
    hiding = false
end

local function paint()
    local st, d = face.st, face.last
    XPBar.DrawFace(face, face.motion.shown, d, st, face.colors, XPBar.Palette(face.colors, st))

    -- The texts are the ones picked for Daylight UI's bar. Those that do not fit side by side stand in the middle as one.

    local t, gap = DR.Texts(d), 2 * Layout.Px(ns.Style.XP.tagInset, face.scale)
    face.left:SetText(t.name or "")
    face.center:SetText(t.percent or "")
    face.right:SetText(t.numbers or "")
    local room = Geometry.Px(face.frame, face.w / 2 - gap)
    local mid = (face.center:GetStringWidth() or 0) / 2
    local comic = ns.XPComic.On(st)
    local thin = face.thin and not comic
    local fits = comic or (face.left:GetStringWidth() or 0) + mid <= room and (face.right:GetStringWidth() or 0) + mid <= room
    if not fits then face.center:SetText(t.all or "") end
    face.left:SetShown(not thin and fits and t.name ~= nil)
    face.right:SetShown(not thin and fits and t.numbers ~= nil)
    face.center:SetShown(not face.thin and (fits and t.percent or not fits and t.all) ~= nil)
    if comic then return ns.XPComic.Ink(face, st, face.colors) end
    ns.XPText.Paint(face, st, face.colors)
end

local function step()
    face.motion:Frame(clock())
    paint()
    if not face.motion:Running() then face.frame:SetScript("OnUpdate", nil) end
end

local function build(host)
    local f = CreateFrame("Frame", nil, host)
    f:SetAllPoints(host)
    f:SetFrameLevel(host:GetFrameLevel() + 3)
    f:EnableMouse(false)
    f:Hide()
    face = XPBar.NewFace(f)
    face.fx = ns.XPFeedback.New(face, { store = function() return face.st end, colors = function() return face.colors end,
        motion = function() return face.motion end })
    f:SetScript("OnSizeChanged", function() if on then RepBar.Draw() end end)
end

local function off()
    if not on then return end
    on = false
    for _, r in ipairs(DR.Pieces()) do hide(r) end
    face.frame:SetScript("OnUpdate", nil)
    face.fx:Drop()
    face.motion, face.last = nil, nil
    ns.Passage.Frame(face.frame, false)
    ns.Shells.Stale("rep")
end

local hooked = false
local function take()
    if on then return end
    on = true
    for _, r in ipairs(DR.Pieces()) do
        hide(r)
        if not hooked then hooksecurefunc(r, "SetAlpha", function() if on and not hiding then hide(r) end end) end
    end
    hooked = true
    ns.Shells.Stale("rep")
    ns.Passage.Frame(face.frame, true)
end

-- The experience bar's settings, with the text size, border and shadow the player gave this bar alone.
local function settings()
    local st, own = XPBar.Settings(), DR.Own()
    if not (own.textSize or own.look) then return st end
    local out, o = {}, own.look
    for k, v in pairs(st) do out[k] = v end
    out.tagSize = own.textSize or out.tagSize
    if o then
        out.border, out.borderSize, out.borderAlpha = o.borderPx > 0, o.borderPx, o.borderAlpha
        out.shadow, out.shadowY = o.shadowPx > 0, o.shadowPx
        if o.border then out.borderColor, out.borderCustom = "custom", o.border end
        if o.shadow then out.shadowColor = o.shadow end
    end
    return setmetatable(out, getmetatable(st))
end

-- Reads Daylight UI's bar and draws it.
function RepBar.Draw()
    local host = wanted() and DR.Frame()
    local d = host and DR.Read()
    if not d then return off() end
    if not face then build(host) end
    local f, st, was = face.frame, settings(), face.last
    local w, h = Geometry.SizePx(host)
    if not (w and h) then return off() end
    take()
    face.st, face.w, face.h = st, math.max(1, math.floor(w + 0.5)), math.max(1, math.floor(h + 0.5))
    XPBar.LayFace(face, st, Layout.Scale(f))
    face.last, face.colors = d, XPBar.Colors(d, st)
    if was and was.label == d.label and face.motion then
        face.motion:SetMotion(Daylight.MotionOn(), st.glide)
        if was.value ~= d.value or was.max ~= d.max then
            if face.motion:Apply(XPBar.Snapshot(d), clock()) then f:SetScript("OnUpdate", step) end
            face.fx:Gained(was, d)
            if Daylight.MotionOn() and d.value > was.value then face.fx:Sweep("under", ns.XPFeedback.REP_SWEEP) end
        end
    else
        face.motion = Construct.XPMotion(XPBar.Snapshot(d), st.glide, Daylight.MotionOn())
    end
    paint()
    face.fx:Restyle()
end

local watched = false
function RepBar.Apply()
    watched = watched or DR.Watch(RepBar.Draw)
    RepBar.Draw()
end

Daylight.Windows.OnSetting(function(scope, path)
    if on and scope == "InfoPanel" and type(path) == "string" and (path == "rep.textSize" or path:find("^rep%.shell")) then RepBar.Draw() end
end)
ns.me.On("Login", RepBar.Apply)
ns.me.On("StyleChanged", RepBar.Apply)
