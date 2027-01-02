local F = require("first_login")
local stub = require("stub")

-- A General setting's redraw leaves slanted ends and shadows that stand (Daylight.lua, "A redraw that leaves standing shapes
-- alone"), and what is drawn is what Daylight UI alone would draw.

local function settle() for _ = 1, 4 do stub.RunTimers() end end

-- A slanted frame. A placing is counted by the points it clears on the frame's masks and its shadow.
local function world(on)
    local DUI, ns = F.login()
    ns.mod.db.enabled = on ~= false
    local S = DUI.Style
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(200, 40)
    f:SetPoint("CENTER")
    f:Show()
    local s = S.Shell(f)
    S.Slant(f, "right", 12)
    local n = { mask = 0, ring = 0 }
    for _, clip in ipairs(S.GetSlant(f).clips) do
        local m = clip.masked and clip.masked.right
        if m and not n[m] then
            n[m] = true
            hooksecurefunc(m, "ClearAllPoints", function() n.mask = n.mask + 1 end)
        end
    end
    hooksecurefunc(s.shadow.TOPLEFT, "ClearAllPoints", function() n.ring = n.ring + 1 end)
    settle()
    local function set(path, value)
        n.mask, n.ring = 0, 0
        DUI:Set("general", path, value)
        settle()
        return n
    end
    set("shadowAlpha", 0.31)        -- the first redraw places and notes
    return DUI, ns, set, f, s
end

local function points(t)
    local out = {}
    for i = 1, t:GetNumPoints() do
        local p, _, q, x, y = t:GetPoint(i)
        out[i] = ("%s %s %.3f %.3f"):format(p, q, x or 0, y or 0)
    end
    return table.concat(out, ", ") .. (" %.3f %s"):format(t:GetWidth() or 0, tostring(t:IsShown()))
end

T.test("a color, opacity or texture places no slant and no shadow again, and the shadow takes its new strength", function()
    local DUI, _, set, _, s = world()
    for path, value in pairs({ shadowAlpha = 0.77, borderColor = { 0.2, 0.4, 0.6 }, windowAlpha = 0.5 }) do
        local n = set(path, value)
        T.eq(n.mask, 0, path .. ": the slant")
        T.eq(n.ring, 0, path .. ": the shadow")
    end
    T.eq(select(4, s.shadow.TOPLEFT:GetVertexColor()), 0.77, "the shadow's strength")
    T.eq(DUI:Get("general", "windowAlpha"), 0.5)
end)

T.test("a new border, corner or shadow size is placed as Daylight UI alone places it", function()
    local drawn = {}
    for _, on in ipairs({ true, false }) do
        local DUI, _, set, f, s = world(on)
        local out = {}
        for _, step in ipairs({ { "borderPx", 5 }, { "cornerPx", 9 }, { "shadowPx", 14 }, { "borderPx", 1 }, { "borderPx", 5 },
            { "shadowPx", 0 }, { "shadowPx", 14 } }) do
            set(step[1], step[2])
            local at = step[1] .. step[2] .. " "
            for key, t in pairs(s.shadow) do out[#out + 1] = at .. key .. " " .. points(t) end
            for i, clip in ipairs(DUI.Style.GetSlant(f).clips) do
                local m = clip.masked and clip.masked.right
                if m then out[#out + 1] = at .. i .. " " .. points(m) end
            end
        end
        table.sort(out)
        drawn[#drawn + 1] = table.concat(out, "\n")
    end
    T.truthy(#drawn[1] > 500, "fixture: pieces are read")
    T.eq(drawn[1], drawn[2])
end)

T.test("a shape placed between two redraws, a hidden shadow piece and a new clip are placed again", function()
    local DUI, _, set, f, s = world()
    DUI.Style.LayoutSlant(f)
    DUI.Style.LayoutShell(s)
    local n = set("shadowAlpha", 0.5)
    T.truthy(n.mask > 0, "the slant after a placing of its own")
    T.truthy(n.ring > 0, "the shadow after a placing of its own")
    s.shadow.LEFT:Hide()
    T.truthy(set("shadowAlpha", 0.6).ring > 0, "a hidden piece")
    T.truthy(s.shadow.LEFT:IsShown(), "shows again")
    local piece = f:CreateTexture()
    DUI.Style.Clip(f, piece, "inner")
    set("shadowAlpha", 0.7)
    T.truthy(#(piece.__masks or {}) > 0, "a new clip is cut")
end)

T.test("a size the game keeps secret is placed at every redraw", function()
    local _, _, set, f = world()
    f.GetWidth = function() return stub.Secret(200) end
    T.truthy(set("shadowAlpha", 0.5).mask > 0)
    T.truthy(set("shadowAlpha", 0.6).mask > 0)
end)

T.test("with PenUltimate UI off every redraw places everything", function()
    local _, _, set = world(false)
    local n = set("shadowAlpha", 0.5)
    T.truthy(n.mask > 0 and n.ring > 0)
end)

T.test("the switch for showing everything only when something changes tells the bars once, on and off, and keeps each pick", function()
    local DUI = world()
    local bars = DUI:GetModule("ActionBars")
    local told, once = 0, 0
    bars.OnSettingChanged = function() told = told + 1 end
    bars.OnSettingsChanged = function() once = once + 1 end
    local before = {}
    for _, a in ipairs(DUI.Fade.Areas()) do before[a.scope .. a.path] = DUI:Get(a.scope, a.path .. ".mode") end
    DUI.Fade.SetAllFloat(true)
    settle()
    T.truthy(DUI.Fade.AllFloat(), "on")
    T.eq(told, 0)
    T.eq(once, 1)
    DUI.Fade.SetAllFloat(false)
    settle()
    T.eq(once, 2)
    for _, a in ipairs(DUI.Fade.Areas()) do T.eq(DUI:Get(a.scope, a.path .. ".mode"), before[a.scope .. a.path], a.path) end
end)
