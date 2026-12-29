local clip = require("chat_clip")
local R = require("reach")
local E = require("edge_world")

-- The game sizes its popups by their text, so a border can lie on a half pixel. The client snaps each side of a texture to a pixel, and
-- a rounding error there puts the two sides of a 1 px line on one pixel (docs/tasks/popup-border.yaml). NOISE stands for that error.

local NOISE = 1e-3
local SIDES = { "top", "bottom", "left", "right" }

local function snap(v) return math.floor(v + 0.5) end

-- The fewest and most rows texture t can fill across side k of a box.
local function rows(ns, t, k)
    local u = ns.Geometry.Px(UIParent, 1) * UIParent:GetEffectiveScale()
    local x0, x1, y0, y1 = clip.Screen(t)
    local a, b = x0 / u, x1 / u
    if k == "top" or k == "bottom" then a, b = y0 / u, y1 / u end
    if a > b then a, b = b, a end
    local least, most = math.huge, 0
    for _, da in ipairs({ -NOISE, 0, NOISE }) do
        for _, db in ipairs({ -NOISE, 0, NOISE }) do
            local n = snap(b + db) - snap(a + da)
            least, most = math.min(least, n), math.max(most, n)
        end
    end
    return least, most
end

local function popup(DUI, ns, at, w, h)
    local px = ns.Geometry.Px(UIParent, 1)
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(w * px, h * px)
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", at * px, -at * px)
    return ns.Shells.Box(DUI.Style.Shell(f, { quiet = true }))
end

T.test("border half px: every side of a box keeps its rows wherever the game puts it", function()
    for _, size in ipairs({ 1, 1.25, 2, 3 }) do
        local DUI, ns = R.load(E.use)
        R.set(ns, "enabled", true)
        R.set(ns, "borderSize", size)
        local band = ns.Construct.Band(size)
        local filled = band.to - band.from
        for _, at in ipairs({ 100, 100.5, 100.25 }) do
            for _, high in ipairs({ 88, 88.5, 88.25 }) do
                local box = popup(DUI, ns, at, 384 + high % 1, high)
                for _, k in ipairs(SIDES) do
                    local least, most = rows(ns, box[k], k)
                    local what = ("size %s, at %s, %s high: the %s line"):format(size, at, high, k)
                    T.eq(least, filled, what)
                    T.eq(most, filled, what .. ", at most")
                end
            end
        end
    end
    R.noErrors()
end)
