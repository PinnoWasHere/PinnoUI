local stub = require("stub")
local P = require("parity")

local U = require("unit_parity")

-- The parity comparer catches what it is there for (parity.lua): each check draws the same small
-- frame twice, changes one thing on the second, and reads back the one difference by its name.

local function build(x)
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(200, 40)
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, -100)
    local s = { frame = f, icons = {} }
    s.back = f:CreateTexture(nil, "BACKGROUND")
    s.back:SetTexture("Interface\\Back")
    s.back:SetVertexColor(0.2, 0.4, 0.6, 0.8)
    s.back:SetAllPoints(f)
    s.name = f:CreateFontString(nil, "OVERLAY")
    s.name:SetFont("Fonts\\A.TTF", 12, "")
    s.name:SetPoint("LEFT", f, "LEFT", 4, 0)
    s.name:SetText("Sapper")
    s.bar = CreateFrame("StatusBar", nil, f)
    s.bar:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -2)
    s.bar:SetSize(100, 10)
    s.bar:SetStatusBarTexture("Interface\\Fill")
    s.bar:SetMinMaxValues(0, 100)
    s.bar:SetValue(40)
    s.mark = s.bar:CreateTexture(nil, "ARTWORK")
    s.mark:SetTexture("Interface\\Mark")
    s.mark:SetSize(2, 10)
    s.mark:SetPoint("LEFT", s.bar:GetStatusBarTexture(), "RIGHT", 0, 0)
    for i = 1, 3 do
        local t = f:CreateTexture(nil, "ARTWORK")
        t:SetTexture("Interface\\Icon" .. i)
        t:SetSize(20, 20)
        t:SetPoint("TOPLEFT", f, "TOPLEFT", 60 + 22 * i, -4)
        s.icons[i] = t
    end
    s.cd = CreateFrame("Cooldown", nil, f)
    s.cd:SetAllPoints(s.icons[1])
    s.cd:SetCooldown(GetTime() - 30, 60)
    return s, { frames = { f }, names = s }
end

-- The differences after change(s) on the second frame, as "name: what".
local function after(change)
    stub.AlphaRule = true
    local _, live = build(0)
    local s, preview = build(500)
    change(s)
    local out = {}
    for _, d in ipairs(P.Diff(live, preview)) do out[#out + 1] = d.name .. ": " .. d.what end
    stub.AlphaRule = nil
    return table.concat(out, "; ")
end

T.test("parity comparer: two frames that draw the same differ in nothing, wherever they stand", function()
    T.eq(after(function() end), "")
    local _, side = build(0)
    T.eq(#P.Pieces(side), 8, "the back, the text, the fill, the mark, three icons and a sweep")
end)

T.test("parity comparer: a moved, recolored, missing, extra or retexted piece is named", function()
    for _, c in ipairs({
        { "icons[2]: place", function(s) s.icons[2]:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 105, -4) end },
        { "back: color", function(s) s.back:SetVertexColor(0.2, 0.4, 0.61, 0.8) end },
        { "back: color", function(s) s.back:SetVertexColor(0.2, 0.4, 0.6, 0.7) end },
        { "icons[3]: missing", function(s) s.icons[3]:Hide() end },
        { "name: missing", function(s) s.name:SetText("") end },
        { "name: art", function(s) s.name:SetText("Zapper") end },
        { "name: size, place", function(s) s.name:SetFont("Fonts\\A.TTF", 13, "") end },
        { "name: art", function(s) s.name:SetFont("Fonts\\A.TTF", 12, "OUTLINE") end },
        { "extra: extra", function(s)
            s.extra = s.frame:CreateTexture(nil, "ARTWORK")
            s.extra:SetTexture("Interface\\Icon1")
            s.extra:SetAllPoints(s.icons[1])
            s.extra:SetVertexColor(1, 0, 0)
        end },
        { "icons[1]: art", function(s) s.icons[1]:SetTexture("Interface\\Other") end },
        { "icons[1]: blend", function(s) s.icons[1]:SetBlendMode("ADD") end },
        { "icons[1]: crop", function(s) s.icons[1]:SetTexCoord(0, 0.5, 0, 1) end },
        { "icons[1]: mask", function(s)
            local m = s.frame:CreateMaskTexture()
            m:SetTexture("Interface\\Mask")
            m:SetAllPoints(s.icons[1])
            s.icons[1]:AddMaskTexture(m)
        end },
        { "mark: place; bar/fill: place", function(s) s.bar:SetValue(45) end },
        { "icons[1]: layer", function(s) s.icons[1]:SetDrawLayer("BACKGROUND", 1) end },
    }) do
        T.eq(after(c[2]), c[1])
    end
end)

T.test("parity comparer: a hidden, clear or clipped piece is no piece", function()
    T.eq(after(function(s)
        s.gone = s.frame:CreateTexture(nil, "ARTWORK")
        s.gone:SetTexture("Interface\\Icon1")
        s.gone:SetAllPoints(s.frame)
        s.gone:SetAlpha(0)
        local clip = CreateFrame("Frame", nil, s.frame)
        clip:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 0, 0)
        clip:SetSize(10, 10)
        clip:SetClipsChildren(true)
        s.cut = clip:CreateTexture(nil, "ARTWORK")
        s.cut:SetTexture("Interface\\Icon1")
        s.cut:SetSize(5, 5)
        s.cut:SetPoint("LEFT", clip, "RIGHT", 1, 0)
    end), "")
    T.eq(after(function(s) s.bar:SetAlpha(0) end), "mark: missing; bar/fill: missing", "a clear parent hides what it holds")
end)

T.test("parity comparer: a frame at another scale draws the same at its own size", function()
    T.eq(after(function(s) s.frame:SetScale(2) end), "")
end)

T.test("parity comparer: a hidden parent hides a side, a clipping one cuts it, a clear one fades it", function()
    local function held(change)
        return function(s)
            local box = CreateFrame("Frame", nil, UIParent)
            box:SetSize(400, 200)
            box:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 500, -100)
            box:SetFrameLevel(s.frame:GetFrameLevel() - 1)
            s.frame:SetParent(box)
            change(box)
        end
    end
    T.eq(after(held(function() end)), "")
    T.eq(select(2, after(held(function(box) box:Hide() end)):gsub("missing", "")), 8, "every piece is missing")
    T.truthy(after(held(function(box)
        box:SetClipsChildren(true)
        box:SetSize(120, 200)
    end)):find("icons[3]: missing", 1, true), "a piece past the clip is missing")
    T.truthy(after(held(function(box) box:SetAlpha(0.5) end)):find("back: color", 1, true), "half clear")
end)

T.test("parity comparer: a piece over another one that lies under it live is named", function()
    local function cover(level)
        return function(s)
            local f = CreateFrame("Frame", nil, s.frame)
            f:SetFrameLevel(s.frame:GetFrameLevel() + level)
            local t = f:CreateTexture(nil, "ARTWORK")
            t:SetTexture("Interface\\Cover")
            t:SetAllPoints(s.icons[2])
        end
    end
    local function both(a, b)
        stub.AlphaRule = true
        local s, live = build(0)
        a(s)
        local s2, preview = build(500)
        b(s2)
        local d = P.Diff(live, preview)
        stub.AlphaRule = nil
        return d
    end
    T.eq(#both(cover(3), cover(7)), 0, "over the icon on both")
    local d = both(cover(3), cover(-1))
    T.truthy(#d > 0, "under it in the preview")
    for _, x in ipairs(d) do T.eq(x.what, "order") end
end)

T.test("parity comparer: a place that cannot be solved is a difference, on both sides too", function()
    local function lose(s)
        local nowhere = CreateFrame("Frame", nil, UIParent)
        s.icons[2]:ClearAllPoints()
        s.icons[2]:SetPoint("TOPLEFT", nowhere, "TOPLEFT", 0, 0)
    end
    T.eq(after(lose), "icons[2]: unresolved")
    stub.AlphaRule = true
    local s, live = build(0)
    lose(s)
    local s2, preview = build(500)
    lose(s2)
    T.truthy(#P.Diff(live, preview) > 0, "neither side is known")
    stub.AlphaRule = nil
end)

T.test("parity comparer: a sweep one percent off is named", function()
    T.eq(after(function(s) s.cd:SetCooldown(GetTime() - 30.6, 60) end), "cd/sweep: share")
end)

-- == The unit pages' world ==

local function differs(w, id) return #w:diff(id) end

T.test("unit parity: the live frame gets its state from the test, never from the preview", function()
    local w = U.load({ class = "DRUID", combo = true })
    w:open("player")
    T.eq(differs(w, "player"), 0)
    local fx = w.ns.WorkspacePlayer.FIXTURE
    fx.UnitPowerType = function() return 3, "ENERGY" end
    fx.UnitPower, fx.UnitPowerMax = 60, 100
    w:put("player", "Layout", "Width", 300)
    T.truthy(differs(w, "player") > 0, "the preview alone is a cat")
end)

T.test("unit parity: a preview that is not drawn again after a control is a difference", function()
    local w = U.load()
    w:open("player", "Layout")
    T.eq(differs(w, "player"), 0)
    local WPv = w.ns.WorkspacePreview
    local draw = WPv.DrawInstance
    WPv.DrawInstance = function() end
    w:put("player", "Layout", "Health height", 40)
    T.truthy(differs(w, "player") > 0, "the page did not draw the new height")
    WPv.DrawInstance = draw
end)

T.test("unit parity: the window and the frame keep their own scales, and the window fits the preview", function()
    local w = U.load()
    w.ns.Daylight.Mover.SetPieceScale(w.ns.Layout.MoverKey(w.ns.Player.KEY), 2)
    w:put("player", "Layout", "Width", 600)
    w:diff("player")
    local frame = w.ns.Workspace.Window().p.frame
    T.near(frame:GetEffectiveScale(), UIParent:GetEffectiveScale(), 1e-9, "the window's own")
    T.near(w:inst("player").Frame().frame:GetEffectiveScale(), 2 * UIParent:GetEffectiveScale(), 1e-9, "the frame's own")
    T.truthy(w.ns.Workspace.Window().specimen:GetScale() < 1, "shown smaller")
end)

T.test("unit parity: an exception excuses the property it names and nothing else", function()
    local w = U.load({ before = function(w)
        w.ns.Daylight.SetOwn("portraits.enabled", true)
        w.ns.Daylight.SetOwn("portraits.target", true)
    end })
    local I = w:open("target")
    T.eq(differs(w, "target"), 0)
    for _, p in ipairs(I.Parts()) do
        local spot = p.Spot and p.Spot()
        if spot then spot.box.housing.art:SetVertexColor(1, 0, 0) end
    end
    local d = w:diff("target")
    T.eq(#d, 1)
    T.eq(d[1].what, "color", "the stand-in's art is excused, its color is not")
end)

T.test("unit parity: every slot of every numbered control is swept", function()
    local w = U.load({ class = "WARRIOR" })
    for _, at in ipairs({ { "player", "Content" }, { "player", "Appearance" }, { "player", "Cast bar" }, { "player", "Swing timer" },
        { "target", "Content" }, { "target", "Appearance" }, { "target", "Cast bar" } }) do
        T.eq(U.unswept(w, at[1], at[2]), "", at[1])
    end
end)
