local stub = require("stub")
local W = require("tot_world")
local load, retarget, mob, ally = W.load, W.retarget, W.mob, W.ally

-- The target of target as one of the comic look's small frames (docs/tasks/p2-secondary.yaml,
-- Style.SECONDARY, Style.ComicSmall): the name inside the body's left end and the percent in from the
-- right end; ink outlines, no bloom, shadow, vibrancy, grain or underline. With the rail on, a name
-- tag over the body's left end, fitted to the name and at least its least width. Values the player stored under Study 029-B keep winning.

local REF = 1.2

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function sameColor(a, b, what)
    for i = 1, 3 do near(a[i], b[i], (what or "color") .. " [" .. i .. "]", 1e-4) end
end

T.test("tot B: the body's material is the comic look's at its small size", function()
    local _, ns = load({ tot = ally({ class = "DRUID" }) })
    local f = ns.Player.TargetTarget.Frame()
    local m, S = f.material, ns.Style.SECONDARY
    local pair = ns.Style.M028.classes.DRUID
    local C, small = ns.Style.COMIC, ns.Style.ComicSmall(ns.TargetTarget.SIZE.h)
    sameColor(m.from, pair[1], "the fill in the class color")
    sameColor(m.to, pair[1], "and flat")
    sameColor(m.border.color, C.ink, "the border in ink")
    near(m.border.size, small["border.size"], "border")
    sameColor(m.bloom.color, pair[1], "the bloom in the class color")
    near(m.bloom.alpha, 0, "no bloom")
    near(m.shadow.alpha, 0, "no shadow")
    near(m.cut, small.cut, "the bevel")
    near(m.tail.cut, small.tail, "and the other end's")
    near(m.comic.keyline.size, small["keyline.size"], "the outer line")
    near(m.comic.plate.alpha, small["plate.alpha"], "no red print")
    near(m.comic.tone.pitch, small["tone.pitch"], "the dots' spacing")
    near(m.comic.fade.width, small["fade.width"], "the lost health's dots")
    near(m.glow, 0, "no vibrancy")
    near(m.grain, 0, "no grain")
    T.eq(m.identity.kind, "none", "no underline")
    sameColor(m.well, C.well, "the dark well")
    local h = m.accents and m.accents.hatch
    T.truthy(h, "the fill's hatch")
    T.truthy(m.accents.fillOnly, "over the fill alone")
    near(h.alpha, S.hatch.alpha, "hatch opacity")
    near(h.pitch, S.hatch.pitch, "hatch spacing")
    sameColor(h.color, { 1, 1, 1 }, "white lines")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("tot B: a reaction pair edges an NPC's body and rail set to the class color", function()
    local _, ns = load({ rail = true, tot = ally() })
    local f = ns.Player.TargetTarget.Frame()
    ns.Player.TargetTarget.Set("border.source", "class")
    ns.Player.TargetTarget.Set("rail.border.source", "class")
    retarget(mob({ reaction = 2 }))
    local hostile = ns.Style.COMIC.reactions.HOSTILE[1]
    sameColor(f.material.border.color, hostile, "the body's border")
    sameColor(f.railBox.border.color, hostile, "the rail's border follows the body's")
end)

T.test("tot B: with the rail on, the name rides a tag at the start of the body's top line, fitted, at least its least width", function()
    local _, ns = load({ rail = true, tot = ally({ name = "Bo" }) })
    local f = ns.Player.TargetTarget.Frame()
    local k = f.px.k / REF
    local box, R, TAG = f.railBox, ns.Style.SECONDARY.rail, ns.Construct.TAG
    local h = math.floor(R.h * k + 0.5)
    T.truthy(f.rail.frame:IsShown(), "the rail")
    T.falsy(f.text.name:IsShown(), "no name inside the body")
    T.eq(stub.Text(f.rail.name), "Bo", "the name on the rail")
    local out = math.floor(TAG.out * h + 0.5)
    near(box.l, math.floor(ns.Player.TargetTarget.Store()["health.cut"] * k + 0.5) - out, "from the bevel, out past it", 1e-6)
    near(box.b, -math.floor(TAG.lift * h + 0.5), "lifted over the body's top")
    near(box.b - box.t, h, "its height", 1e-6)
    near(box.r - box.l, math.floor(R.minW * k + 0.5), "a short name: the least width", 1)
    near(box.border.size, R.rim, "its rim")
    T.truthy(f.px.head >= -box.t and f.px.head <= -box.t + 1, "the mover covers the rail")

    -- A longer name fits its rail: its place in, the name, the pad, the bevel.

    retarget(ally({ name = "Abcdefghijkl" }))
    local nameW = f.rail.name:GetStringWidth() * f.px.k
    local chrome = (R.x + R.pad + R.cut) * k
    T.truthy(nameW + chrome > R.minW * k, "a name longer than the least")
    near(f.railBox.r - f.railBox.l, math.ceil(nameW) + chrome, "fitted to the name", 1)

    -- A name wider than the body stops its rail at the body's right end.

    retarget(ally({ name = "Abcdefghijklmnopqrstuvwxyz" }))
    near(f.railBox.r + out, f.px.W, "never past the body", 1)
end)

T.test("tot B: the rail's name is ink, at the tag's size and face", function()
    local _, ns = load({ tot = ally() })
    local inst = ns.Player.TargetTarget
    local st = inst.Store()
    T.eq(st["rail.level.on"], false, "no level")
    T.eq(st["rail.glow.alpha"], 0, "no rail glow")
    near(st["rail.name.size"], ns.Style.SECONDARY.rail.size, "its size")
    T.eq(st["rail.name.font"], ns.Style.SECONDARY.font)
    sameColor({ inst.Frame().rail.name:GetTextColor() }, ns.Style.IDENTITY_RAIL.ink, "ink on the paper")
end)

T.test("tot B: the percent's place, size and baseline are the study's, white by default", function()
    local _, ns = load({ tot = ally() })
    local f = ns.Player.TargetTarget.Frame()
    local g, k = f.px, f.px.k / REF
    local pb = f.boxes.percent
    T.eq(pb.align, "RIGHT")
    local V, S = ns.TargetTarget.TEXT.percent, ns.Style
    near(pb.x, g.W - math.floor(V.inset * k + 0.5), "inset", 1)
    near(pb.px, V.size * k, "size", 0.01)
    near(pb.top + S.UNIT.ascent * pb.px, g.H * V.fraction, "baseline", 1e-6)
    sameColor({ f.text.percent:GetTextColor() }, S.COMIC.white, "white")
    ns.Player.TargetTarget.Set("percent.source", "classdark")
    sameColor({ f.text.percent:GetTextColor() }, S.DarkInk(S.M028.classes.SHAMAN[2], S.TEXT_DARK.darkness),
        "Class (dark): the pair's end, darkened (docs/tasks/text-classdark.yaml)")
    T.falsy(f.text.caption:IsShown(), "no caption by default")
end)

T.test("tot B: heals and absorbs predicted, as Daylight UI's target of target", function()
    local _, ns = load({ tot = ally() })
    local st = ns.Player.TargetTarget.Store()
    T.eq(st.predictHeals, true)
    T.eq(st.predictAbsorbs, true)
end)

T.test("tot B: values saved under 029-B carry over and keep winning", function()
    local _, ns = load({ on = false, tot = ally() })
    local s = ns.Layout.Store("targettarget")
    s["name.size"], s["caption.show"], s["health.mode"], s["percent.size"] = 15.5 / REF, true, "chromatic", 13 / REF
    s.w = 150 / REF
    ns.mod.db.targettarget.enabled = true
    ns.Player.TargetTarget.Apply()
    local f = ns.Player.TargetTarget.Frame()
    local k = f.px.k / REF
    T.truthy(f.text.caption:IsShown(), "a caption the player showed stays")
    near(f.boxes.percent.px, 13 * k, "the stored percent size", 0.01)
    near(f.px.W, math.floor(150 * k + 0.5), "the stored width", 1)
    T.truthy(ns.Player.TargetTarget.Set("rail.on", false))
    near(f.boxes.name.px, 15.5 * k, "the stored name size, inside the body with the rail off", 0.01)
end)

T.test("tot B: a secret name goes whole to the rail and is never measured", function()
    local _, ns = load({ rail = true, tot = ally() })
    retarget(ally({ name = stub.Secret("Briscol") }))
    T.eq(table.concat(stub.errors, "\n"), "")
    T.truthy(ns.Player.TargetTarget.Frame().rail.frame:IsShown())
end)
