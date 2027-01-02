local stub = require("stub")
local W = require("plates_world")
require("former_look").Use()

-- Enemy nameplates, the face gradient and its controls (docs/tasks/p2-plates.yaml "gradient"):
-- the face runs Study 040's pair from its light end to its dark end, the page's swatches show the
-- pair the page's preview draws, a pick turns the set's face to Custom colors from that pair, and the page
-- says what Daylight UI's threat colors do to the face in combat.

local function near(a, b, what, tol)
    T.truthy(type(a) == "number" and type(b) == "number" and math.abs(a - b) <= (tol or 1e-4),
        (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function sameColor(a, b, what)
    T.truthy(type(a) == "table", (what or "color") .. ": a color")
    for i = 1, 3 do near(a[i], b[i], (what or "color") .. " [" .. i .. "]") end
end

local function skin(ns, p) return ns.Plates.States()[p] end
local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

-- A study hex as { r, g, b }, read independently of Style.
local function hex(h)
    return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 }
end

-- Study 040-A and 040-R2 (npReactions; C.classes is Study 028's): stop 0 at the fill's left,
-- stop 1 at its right, at strength 90 %.
local STUDY = {
    hostile = { hex("ef6252"), hex("b52c32") },
    neutral = { hex("e9c35c"), hex("b88825") },
    rogue = { hex("ffdf49"), hex("eab308") },
}

local function face(s)
    local g = s.tex.face.__gradient
    T.truthy(g, "the face has a gradient")
    return g[1], { g[2].r, g[2].g, g[2].b }, { g[3].r, g[3].g, g[3].b }, g[2].a, g[3].a
end

-- == The face ==

T.test("gradient: the face runs the study's pair light to dark, left to right, per reaction and class", function()
    local _, ns = W.load()
    for _, case in ipairs({
        { "nameplate1", W.mob(), STUDY.hostile, "hostile" },
        { "nameplate2", W.neutral(), STUDY.neutral, "neutral" },
        { "nameplate3", W.hostilePlayer("Quickblade", "ROGUE"), STUDY.rogue, "a hostile rogue" },
    }) do
        local s = skin(ns, W.show(case[1], case[2]))
        local how, lo, hi, a1, a2 = face(s)
        T.eq(how, "HORIZONTAL", case[4] .. ": left to right")
        sameColor(lo, case[3][1], case[4] .. ": the light end at the left")
        sameColor(hi, case[3][2], case[4] .. ": the dark end at the right")
        near(a1, 0.9, case[4] .. ": the study's strength")
        near(a2, 0.9, case[4] .. ": the study's strength")
        T.truthy(s.tex.face:IsShown(), case[4] .. ": shown")
        T.eq(s.fill:GetAlpha(), 0, case[4] .. ": Daylight UI's fill held under it")
    end
    noErrors()
end)

T.test("gradient: with Threat look Fill the threat color takes the light end and the pair keeps the dark end", function()
    local _, ns = W.load()
    ns.mod.db.plates.threatLook = "fill"
    local p = W.show("nameplate1", W.neutral())
    local s = skin(ns, p)
    local aggro = hex("eb3330")
    p.threatNow, p.threatState = aggro, "aggro"
    ns.Plates.Repaint()
    local _, lo, hi = face(s)
    sameColor(lo, aggro, "the study's colors = [threat, pair[1]]")
    sameColor(hi, STUDY.neutral[2], "the neutral pair's dark end")
    p.threatNow, p.threatState = nil, nil
    ns.Plates.Repaint()
    _, lo, hi = face(s)
    sameColor(lo, STUDY.neutral[1], "out of threat, the pair again")
    sameColor(hi, STUDY.neutral[2])
    noErrors()
end)

-- == The page ==

local function openTab(ns, tab)
    ns.Workspace.Open("plates")
    ns.Workspace.SelectTab(tab)
    return ns.Workspace.Window()
end

local function controls(ns, tab)
    local out = {}
    for _, row in ipairs(openTab(ns, tab).page.rows) do
        for _, c in ipairs(row.controls or {}) do
            local l = type(c) == "table" and c.label and T.label(c)
            if l then out[l] = c end
        end
    end
    return out
end

local function headings(ns, tab)
    local out = {}
    for _, row in ipairs(openTab(ns, tab).page.rows) do
        if row.section then out[#out + 1] = row.section.heading:GetText() .. ": " .. (row.section.noted or "") end
    end
    return out
end

local function editSet(ns, set)
    controls(ns, 1)["Settings for"].o.set(set)
end

T.test("gradient page: the face controls say they set the gradient's ends and show the preview's colors", function()
    local _, ns = W.load()
    W.show("nameplate1", W.neutral())
    local c = controls(ns, 2)
    T.truthy(c["Health bar color"], "the source of the face's colors")
    local light, dark = c["Health bar gradient: light end"], c["Health bar gradient: dark end"]
    T.truthy(light and dark, "each swatch names its end")
    sameColor(light.o.get(), STUDY.hostile[1], "the preview's hostile mobs, not the neutral one up")
    sameColor(dark.o.get(), STUDY.hostile[2], "and its dark end")
    T.eq(light.field:GetText(), ns.Style.ToHex(STUDY.hostile[1]), "the swatch's field shows it")

    W.show("nameplate2", W.hostilePlayer("Quickblade", "ROGUE"))
    W.target("nameplate2")
    editSet(ns, "target")
    c = controls(ns, 2)
    sameColor(c["Health bar gradient: light end"].o.get(), STUDY.hostile[1], "the targeted plate's set too, with a rogue targeted")
    sameColor(c["Health bar gradient: dark end"].o.get(), STUDY.hostile[2])
    ns.Workspace.Close()
    noErrors()
end)

T.test("gradient page: picking an end while the face follows the unit switches to Custom from the shown pair", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.neutral())
    local s = skin(ns, p)
    editSet(ns, "other")
    local c = controls(ns, 2)
    T.eq(ns.Plates.Opt("faceSource", "other"), "pair")
    local pick = { 0.2, 0.6, 0.9 }
    c["Health bar gradient: light end"].o.set(pick)
    stub.RunTimers()
    T.eq(ns.Get("plates.other.faceSource"), "custom", "the set's face is Custom now")
    sameColor(ns.Get("plates.other.faceLight"), pick, "the end picked")
    sameColor(ns.Get("plates.other.faceDark"), STUDY.hostile[2], "the other end as it was shown")
    local _, lo, hi = face(s)
    sameColor(lo, pick, "the face's light end")
    sameColor(hi, STUDY.hostile[2], "the face takes the shown dark end")
    T.isnil(rawget(ns.mod.db.plates, "target"), "the targeted plate's set untouched")

    -- Once Custom, a pick changes only its own end.
    local dark = { 0.1, 0.1, 0.3 }
    controls(ns, 2)["Health bar gradient: dark end"].o.set(dark)
    stub.RunTimers()
    sameColor(ns.Get("plates.other.faceLight"), pick, "the light end kept")
    sameColor(ns.Get("plates.other.faceDark"), dark)
    ns.Workspace.Close()
    noErrors()
end)

T.test("gradient page: Threat look says what threat does in a group, with the fill opacity beside", function()
    local _, ns = W.load()
    W.show("nameplate1", W.mob())
    local c = controls(ns, 2)
    T.truthy(c["Threat look"], "Threat look sits on the Body tab")
    T.isnil(c["Threat as fill"], "the old check is gone")
    T.truthy(c["Threat fill opacity (%)"], "the fill opacity beside it")
    T.truthy(c["Threat fill opacity (%)"].o.hidden(), "hidden while the look is Off, the default")
    local function says(text)
        for _, h in ipairs(headings(ns, 2)) do if h:find(text, 1, true) then return true end end
        return false
    end
    T.truthy(says("In a group: The plates look as they do solo"), "Off says the plates look as solo")
    T.truthy(c["Threat look"].o.disabled(), "it waits for Threat colors, which Daylight UI leaves off")
    ns.DUI:Set("Nameplates", "threat", true)
    T.falsy(controls(ns, 2)["Threat look"].o.disabled(), "and can be picked once they are on")
    c["Threat look"].o.set("fill")
    stub.RunTimers()
    T.eq(ns.Get("plates.target.threatLook"), "fill", "saved into the set the page edits")
    T.truthy(says("Daylight UI's threat color fills the health bar, from its light end"), "Fill only says so")
    T.falsy(controls(ns, 2)["Threat fill opacity (%)"].o.hidden(), "the opacity shows with a fill")
    controls(ns, 2)["Threat look"].o.set("all")
    stub.RunTimers()
    T.truthy(says("with its threat border and glow"), "All says so")
    ns.Workspace.Close()
    noErrors()
end)
