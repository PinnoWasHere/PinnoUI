local stub = require("stub")
local W = require("secondary_world")
local load, repet, beast, setting = W.load, W.repet, W.beast, W.setting

-- The pet in Study 042-A C Quiet Chromatic (docs/tasks/p2-secondary.yaml): the unit factory on
-- "pet", shipped off, standing in for Daylight UI's pet while its switch is on; a square body
-- in a graphite edge with the name inside, a quiet bloom, the power lane, no cast bar; and a
-- hunter pet's happiness, which Daylight UI's pet frame shows and a stand-in would lose.

local REF = 1.2

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function sameColor(a, b, what)
    for i = 1, 3 do near(a[i], b[i], (what or "color") .. " [" .. i .. "]", 1e-4) end
end

-- A hunter's pet in mood (1 to 3), its damage percent and loyalty rate, as the client answers.
local function hunter(mood, damage)
    _G.HasPetUI = function() return true, true end
    _G.C_PetInfo = { GetPetHappiness = function() return mood, damage or 100, 0 end }
end

local function noHunter()
    _G.HasPetUI = function() return true, false end
    _G.C_PetInfo = { GetPetHappiness = function() return nil end }
end

T.test("pet: ships off; nothing is taken and Daylight UI's pet stays", function()
    local DUI, ns = load({ pet = beast() })
    T.eq(ns.mod.db.pet.enabled, false, "the module's default")
    T.falsy(ns.Player.Pet.StoodIn())
    T.falsy(DUI.APIReport.StoodIn("pet"))
    T.eq(setting(DUI, "pet.enabled"), true)
    T.isnil(ns.Player.Pet.Frame(), "no frame built")
end)

T.test("pet: the switch takes Daylight UI's pet; a secure button; off gives it back", function()
    local DUI, ns = load({ on = "pet", pet = beast() })
    local inst = ns.Player.Pet
    T.truthy(inst.StoodIn())
    T.eq(setting(DUI, "pet.enabled"), false, "Daylight UI's is off")
    T.eq(setting(DUI, "focus.enabled"), true, "the focus is not touched")
    local b = inst.Frame().frame
    T.eq(b:GetName(), "PenUltimateUIPetFrame")
    T.truthy(b:IsProtected())
    T.eq(b:GetAttribute("unit"), "pet")
    T.eq(b:GetAttribute("*type1"), "target")
    T.truthy(inst.Frame().unitWatch, "the game's unit watch")
    ns.mod.db.pet.enabled = false
    inst.Apply()
    T.eq(setting(DUI, "pet.enabled"), true, "given back")
    T.falsy(b:IsShown())
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("pet: a new pet swaps the unit on UNIT_PET for the player; none hides it", function()
    local _, ns = load({ on = "pet", pet = beast({ name = "Duskfang" }) })
    local f = ns.Player.Pet.Frame()
    T.eq(stub.Text(f.text.name), "Duskfang")
    stub.units.pet = beast({ name = "Grimtooth" })
    stub.FireEvent("UNIT_PET", "party1")
    T.eq(stub.Text(f.text.name), "Duskfang", "another owner's pet is not this one")
    repet(beast({ name = "Grimtooth" }))
    T.eq(stub.Text(f.text.name), "Grimtooth")
    repet(nil)
    T.falsy(f.frame:IsShown(), "hidden with no pet")
end)

T.test("pet: 148 x 24 at the small frames' look: ink edge, name inside, no bloom, hatch", function()
    local _, ns = load({ on = "pet", pet = beast() })
    local inst = ns.Player.Pet
    local f = inst.Frame()
    local g, k = f.px, f.px.k / REF
    near(g.W, math.floor(148 * k + 0.5), "width", 1)
    near(g.H, math.floor(24 * k + 0.5), "height", 1)
    local S, C, small = ns.Style.SECONDARY, ns.Style.COMIC, ns.Style.ComicSmall(24)
    T.eq(inst.Store()["health.cut"], small.cut, "the small look's bevel")
    local m = f.material
    sameColor(m.border.color, C.ink, "ink edge")
    near(m.border.size, small["border.size"], "its size")
    near(m.bloom.alpha, 0, "no bloom")
    sameColor(m.from, C.reactions.FRIENDLY[1], "a friendly pet's reaction pair, as Daylight UI colors it")
    T.truthy(m.accents and m.accents.hatch, "the hatch")
    T.falsy(f.rail.frame:IsShown(), "no rail")
    T.truthy(f.text.name:IsShown(), "the name inside")
    local nb, pb = f.boxes.name, f.boxes.percent
    T.eq(nb.align, "LEFT")
    near(nb.x, math.floor(S.name.inset * k + 0.5), "the name's inset", 1)
    near(nb.px, math.min(S.name.size, S.name.share * 24) * k, "the name's size", 0.01)
    near(nb.top + ns.Style.UNIT.ascent * nb.px, g.H * S.name.fraction, "the name's baseline", 1e-6)
    near(pb.px, math.min(S.value.size, S.value.share * 24) * k, "the percent's size", 0.01)
    sameColor({ f.text.name:GetTextColor() }, C.text, "the name in cream")
    sameColor({ f.text.percent:GetTextColor() }, C.white, "the percent in white")
    T.isnil(inst.cast, "no cast bar")
    T.truthy(f.power:IsShown(), "the power lane")
    near(g.P, math.floor(S.power.h * k + 0.5), "its height", 1)
    near(g.y2 - g.H, math.floor(S.power.gap * k + 0.5), "its gap under the body", 1)
end)

T.test("pet: a hunter pet's mood beside the body, in its color; a new mood repaints", function()
    hunter(3, 125)
    local _, ns = load({ on = "pet", pet = beast() })
    local inst = ns.Player.Pet
    local f = inst.Frame()
    local part
    for _, p in ipairs(inst.Parts()) do if p.Cue then part = p end end
    T.truthy(part, "the happiness part")
    local cue = part.Cue()
    T.truthy(cue:IsShown(), "shown for a hunter pet")
    local HP = ns.Style.PET_HAPPINESS
    local k = f.px.k / REF
    near(cue:GetWidth() * f.px.k, math.floor(HP.size * k + 0.5), "its size", 1)
    local p1, rel, p2 = cue:GetPoint(1)
    T.eq(p1, "RIGHT")
    T.eq(rel, f.health, "beside the body")
    T.eq(p2, "LEFT")
    local function face(i, want, what)
        for n, t in ipairs(cue.faces) do T.eq(t:IsShown(), n == i, what .. ": face " .. n) end
        T.eq(cue.faces[i].icon, HP.MOODS[i])
        sameColor({ cue.faces[i].fill:GetVertexColor() }, want, what)
    end
    face(3, HP.colors[3], "happy")
    hunter(1)
    stub.FireEvent("UNIT_HAPPINESS", "pet")
    stub.RunTimers()
    face(1, HP.colors[1], "unhappy")
    T.truthy(inst.Set("happiness.unhappy", { 0.1, 0.2, 0.3 }))
    face(1, { 0.1, 0.2, 0.3 }, "its own color")
    T.truthy(inst.Set("happiness.on", false))
    T.falsy(cue:IsShown(), "off")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("pet: no mood for a pet that is not a hunter's, nor for a hidden answer", function()
    noHunter()
    local _, ns = load({ on = "pet", pet = beast() })
    local part
    for _, p in ipairs(ns.Player.Pet.Parts()) do if p.Cue then part = p end end
    T.falsy(part.Cue():IsShown(), "a warlock's demon has no mood")
    hunter(stub.Secret(2))
    stub.FireEvent("UNIT_HAPPINESS", "pet")
    T.falsy(part.Cue():IsShown(), "a secret mood draws nothing")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("pet: the mood's tooltip names the mood and its damage", function()
    hunter(2, 100)
    _G.PET_HAPPINESS2 = "Content"
    _G.PET_DAMAGE_PERCENTAGE = "Pet is doing %d%% damage"
    local tip = { lines = {} }
    function tip:SetOwner(owner) self.owner = owner end
    function tip:AddLine(text) self.lines[#self.lines + 1] = text end
    function tip:Show() self.shown = true end
    function tip:Hide() self.shown = false end
    local was = rawget(_G, "GameTooltip")
    _G.GameTooltip = tip
    local _, ns = load({ on = "pet", pet = beast() })
    local part
    for _, p in ipairs(ns.Player.Pet.Parts()) do if p.Cue then part = p end end
    local cue = part.Cue()
    cue:GetScript("OnEnter")(cue)
    T.truthy(tip.shown, "shown")
    T.eq(tip.owner, cue)
    T.eq(table.concat(tip.lines, " | "), "Content | Pet is doing 100% damage")
    cue:GetScript("OnLeave")(cue)
    T.falsy(tip.shown, "hidden")
    _G.GameTooltip = was
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("pet: in a fight, pet changes, moods and settings change nothing protected", function()
    hunter(3)
    local _, ns = load({ on = "pet", pet = beast() })
    local inst = ns.Player.Pet
    stub.secure = true
    stub.EnterCombat()
    local steps = {
        function() repet(nil) end,
        function() repet(beast({ name = "Grimtooth" })) end,
        function() hunter(1); stub.FireEvent("UNIT_HAPPINESS", "pet") end,
        function() inst.Set("happiness.size", 20) end,
        function() inst.Set("w", 180 / REF) end,
    }
    for i, step in ipairs(steps) do
        local ok, err = pcall(step)
        T.truthy(ok, "step " .. i .. ": " .. tostring(err))
    end
    stub.LeaveCombat()
    stub.secure = false
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("pet page: every layer it draws has its color, opacity and size, each changing and resetting", function()
    hunter(3)
    local _, ns = load({ on = "pet", pet = beast() })
    local labels, swept = W.sweep(ns, "pet", "PenUltimate UI pet")
    for _, label in ipairs({ "PenUltimate UI pet", "Width (px)", "Height (px)", "Scale %", "Border color",
        "Border opacity", "Border thickness (px)", "Bloom opacity", "Diagonal line color", "Diagonal line opacity (%)",
        "Name color", "Name opacity (%)", "Name size (px)", "Percent color", "Percent size (px)", "Show power",
        "Power height (px)", "Power fill opacity (%)", "Show happiness", "Happiness size (px)", "Unhappy color",
        "Content color", "Happy color", "Happiness opacity (%)" }) do
        T.truthy(labels[label], "a control: " .. label)
    end
    T.truthy(swept >= 50, "controls swept: " .. swept)
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("pet: its happiness reads are scanned and compare, format and do arithmetic on no secret", function()
    local scan = require("secret_scan")
    T.eq(table.concat(scan.run("pet"), "\n"), "")
end)
