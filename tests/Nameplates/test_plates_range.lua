local stub = require("stub")
local W = require("plates_world")

-- Enemy nameplates, native fix 2 (docs/tasks/p2-plates.yaml): a skinned plate fades exactly when
-- and as much as Daylight UI's own plate. Every alpha on a plate comes from outside the skin: the
-- game's plate (its distance and occlusion fade, set by the client on the frame Daylight UI's plate
-- hangs from) and Daylight UI's plate (Plate.Dim: "Fade other plates" and "Fade out of range
-- enemies"). The skin hangs under the bar holder and adds no alpha of its own, so what the
-- player sees on its body, face and rail is the bar holder's effective alpha.

local function skin(ns, p) return ns.Plates.States()[p] end
local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

local function near(a, b, what)
    T.truthy(type(a) == "number" and type(b) == "number" and math.abs(a - b) <= 1e-6,
        (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

-- The game's plate for unit (the frame the client fades).
local function gamePlate(unit) return C_NamePlate.GetNamePlateForUnit(unit) end

-- The alpha a player sees on each drawn piece of skin s.
local function seen(s)
    return {
        root = s.root:GetEffectiveAlpha(),
        body = s.body:GetEffectiveAlpha(),
        rail = s.rail:GetEffectiveAlpha(),
        name = s.nameText:GetEffectiveAlpha(),
        face = s.tex.face:GetEffectiveAlpha(),
        well = s.tex.well:GetEffectiveAlpha(),
    }
end

-- Every drawn piece of skin s shows at want, Daylight UI's bar holder's effective alpha.
local function fadesWith(s, p, want, what)
    near(p.hp:GetEffectiveAlpha(), want, what .. ": Daylight UI's bar holder")
    for key, a in pairs(seen(s)) do near(a, want, what .. ": " .. key) end
end

-- A world with motion off (Daylight UI's fades land at once), a mage who knows Fireball, and the
-- Elder Mottled Boar (neutral, as in the owner's report) on nameplate1, skinned.
local function boar(range)
    local DUI, ns = W.load({ friendly = true })
    DUI.DB.General().motion = false
    stub.units.player.class = "MAGE"
    stub.knownSpells[133] = true
    stub.FireEvent("SPELLS_CHANGED")
    local p = W.show("nameplate1", W.mob("Elder Mottled Boar", { reaction = 4, level = 8, spellRange = range }))
    local s = skin(ns, p)
    T.truthy(s and s.on, "the boar is skinned")
    stub.RunTickers()
    return DUI, ns, p, s
end

T.test("plates range: the game's distance fade dims the skin exactly as Daylight UI's plate", function()
    local _, ns, p, s = boar(true)
    fadesWith(s, p, 1, "close")
    gamePlate("nameplate1"):SetAlpha(0.6)
    fadesWith(s, p, 0.6, "far, the game's plate at 0.6")
    W.switch(ns, false)
    near(p.hp:GetEffectiveAlpha(), 0.6, "plates off: Daylight UI's own plate fades the same")
    noErrors()
end)

T.test("plates range: Daylight UI's out-of-range fade dims the skin when and as much as its own plate", function()
    local DUI, ns, p, s = boar(false)
    fadesWith(s, p, 1, "range fade off (the default): no fade at any distance")
    DUI:Set("Nameplates", "rangeFade", true)
    DUI:Set("Nameplates", "rangeAlpha", 0.45)
    stub.RunTimers()
    stub.RunTickers()
    fadesWith(s, p, 0.45, "Fireball can't reach it")
    stub.units.nameplate1.spellRange = true
    stub.RunTickers()
    fadesWith(s, p, 1, "Fireball reaches it")
    stub.units.nameplate1.spellRange = false
    stub.RunTickers()
    gamePlate("nameplate1"):SetAlpha(0.6)
    fadesWith(s, p, 0.45 * 0.6, "out of reach and far")
    W.switch(ns, false)
    near(p.hp:GetEffectiveAlpha(), 0.45 * 0.6, "plates off: the same alpha")
    noErrors()
end)

T.test("plates range: under the owner's settings (no range fade, Fade other plates at 0.6) only a target dims", function()
    local DUI, _, p, s = boar(false)
    DUI:Set("Nameplates", "dimOthers", true)
    DUI:Set("Nameplates", "dimAlpha", 0.6)
    stub.RunTimers()
    stub.RunTickers()
    fadesWith(s, p, 1, "no target, out of reach")
    stub.units.nameplate1.spellRange = true
    stub.RunTickers()
    fadesWith(s, p, 1, "no target, in reach")
    W.show("nameplate2", W.mob("Kobold"))
    W.target("nameplate2")
    fadesWith(s, p, 0.6, "another unit targeted")
    W.target("nameplate1")
    fadesWith(s, p, 1, "the boar targeted")
    noErrors()
end)

T.test("plates range: the skin writes no alpha on Daylight UI's plate and ignores no parent's", function()
    local _, ns, p, s = boar(true)
    T.eq(p:GetAlpha(), 1, "Daylight UI's plate")
    T.eq(p.hp:GetAlpha(), 1, "its bar holder")
    T.eq(p.health:GetAlpha(), 1, "its health bar")
    T.eq(s.root:GetParent(), p.hp, "the root hangs under the bar holder")
    local function walk(r)
        T.falsy(rawget(r, "__ignoreParentAlpha"), "a skin region ignores its parent's alpha")
        if r.GetChildren then for _, c in ipairs({ r:GetChildren() }) do walk(c) end end
        if r.GetRegions then for _, c in ipairs({ r:GetRegions() }) do walk(c) end end
    end
    walk(s.root)
    for _, key in ipairs({ "well", "face", "tap", "veil", "hatch" }) do
        T.falsy(rawget(s.tex[key], "__ignoreParentAlpha"), key)
    end
    T.eq(ns.Plates.States()[p], s)
    noErrors()
end)
