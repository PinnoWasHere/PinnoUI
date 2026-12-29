-- The Target's shade of damage over time under the comic look (Render.DotVeilLay): it leans as the health's printed end does.
local stub = require("stub")
local W = require("target_world")

local function dots(DUI, left)
    DUI.Dots.Left = function(unit) return unit == "target" and left or nil end
    DUI.Fire("DotsChanged", DUI.Dots.KeyOf("target"))
end

local function clean() T.eq(table.concat(stub.errors, "\n"), "") end

T.test("target shade: it leans with the health's printed end and starts on it", function()
    local DUI, ns = W.load({ target = W.mob({ health = 64, maxHealth = 100 }) })
    local I = ns.Player.Target
    dots(DUI, 20)
    local f, veil = I.Frame(), I.signals.Veil()
    local moved = {}
    hooksecurefunc(veil.shade, "SetVertexOffset", function(_, i, x) moved[i] = x end)
    I.Layout()
    local m = f.health.material
    T.truthy(I.FillRight(), "fixture: the Target's health ends on its left")
    T.truthy(m.print.line:IsShown(), "fixture: the comic end")
    local cut, top = ns.Construct.Ends(m.laidCut, m.mirror, m.shape)
    T.truthy(cut > 0, "fixture: a slanted end")
    local out = -cut * ns.Geometry.Px(f.health, 1)
    T.near(moved[1], top and 0 or out, 1e-6, "its top on the printed end's")
    T.near(moved[2], top and out or 0, 1e-6, "its foot")
    T.eq(moved[3], moved[1], "the far end leans the same")
    T.eq(moved[4], moved[2])
    T.eq(select(2, veil.bar:GetPoint(1)), f.health:GetStatusBarTexture(), "from the health's edge")
    T.eq(veil.shade:GetNumMaskTextures(), 2, "cut to both ends of the body")
    T.truthy(veil:GetFrameLevel() < f.text.layer:GetFrameLevel(), "behind the numbers")
    clean()
end)
