local stub = require("stub")
local W = require("secondary_world")
local load, refocus, mob, ally, setting = W.load, W.refocus, W.mob, W.ally, W.setting

-- The focus as one of the comic look's small frames (docs/tasks/p2-secondary.yaml): the unit factory
-- on "focus", shipped off, standing in for Daylight UI's focus while its switch is on; the
-- 210 x 30 body under a name rail, then the power lane and the cast lane Daylight UI's focus
-- shows.

local REF = 1.2

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function sameColor(a, b, what)
    for i = 1, 3 do near(a[i], b[i], (what or "color") .. " [" .. i .. "]", 1e-4) end
end

T.test("focus: ships off; nothing is taken and Daylight UI's focus stays", function()
    local DUI, ns = load({ focus = mob() })
    T.eq(ns.mod.db.focus.enabled, false, "the module's default")
    T.falsy(ns.Player.Focus.StoodIn())
    T.falsy(DUI.APIReport.StoodIn("focus"))
    T.eq(setting(DUI, "focus.enabled"), true)
    T.isnil(ns.Player.Focus.Frame(), "no frame built")
end)

T.test("focus: the switch takes Daylight UI's focus; a secure button that targets, opens the menu, pings", function()
    local DUI, ns = load({ on = "focus", focus = mob() })
    local inst = ns.Player.Focus
    T.eq(inst.description, ns.Player.UNITS.focus)
    T.truthy(inst.StoodIn())
    T.eq(setting(DUI, "focus.enabled"), false, "Daylight UI's is off")
    T.eq(setting(DUI, "target.enabled"), true, "the target frame is not touched")
    T.eq(setting(DUI, "targettarget.enabled"), true)
    local b = inst.Frame().frame
    T.eq(b:GetName(), "PenUltimateUIFocusFrame")
    T.truthy(b:IsProtected())
    T.eq(b:GetAttribute("unit"), "focus")
    T.eq(b:GetAttribute("*type1"), "target")
    T.eq(b:GetAttribute("*type2"), "togglemenu")
    T.truthy(inst.Frame().unitWatch, "the game's unit watch")
    T.truthy(b:IsShown())
    ns.mod.db.focus.enabled = false
    inst.Apply()
    T.eq(setting(DUI, "focus.enabled"), true, "off gives it back")
    T.falsy(b:IsShown())
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("focus: a new focus swaps the unit; no focus hides it by the unit watch", function()
    local _, ns = load({ on = "focus", focus = mob({ name = "Kobold" }) })
    local f = ns.Player.Focus.Frame()
    T.eq(stub.Text(f.rail.name), "Kobold")
    refocus(ally({ name = "Ironfell", class = "WARRIOR" }))
    T.eq(stub.Text(f.rail.name), "Ironfell")
    sameColor(f.material.from, ns.Style.M028.classes.WARRIOR[1], "a player's class fills it")
    ns.Player.Focus.Set("border.source", "class")
    sameColor(f.material.border.color, ns.Style.M028.classes.WARRIOR[1], "and edges it when set to")
    refocus(nil)
    T.falsy(f.frame:IsShown(), "hidden with no focus")
    refocus(mob({ name = "Sapper" }))
    T.truthy(f.frame:IsShown())
    sameColor(f.material.from, ns.Style.COMIC.reactions.HOSTILE[1], "a hostile reaction's fill")
    sameColor(f.material.border.color, ns.Style.COMIC.reactions.HOSTILE[1], "and its edge")
end)

T.test("focus: a level the game hides is the skull, as on the target frame", function()
    local _, ns = load({ on = "focus", focus = mob({ level = -1, classification = "elite" }) })
    local rail = ns.Player.Focus.Frame().rail
    T.truthy(rail.skull and rail.skull:IsShown(), "the skull")
    T.falsy(rail.level:IsShown(), "in the level's place")
    refocus(mob({ level = 58 }))
    T.falsy(rail.skull:IsShown(), "gone for a level that shows")
    T.truthy(rail.level:IsShown())
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("focus: 210 x 30 at the small frames' look: the bevel, the name tag, the percent", function()
    local _, ns = load({ on = "focus", focus = mob() })
    local inst = ns.Player.Focus
    local f = inst.Frame()
    local g, k = f.px, f.px.k / REF
    near(g.W, math.floor(210 * k + 0.5), "width", 1)
    near(g.H, math.floor(30 * k + 0.5), "height", 1)
    local S, TAG = ns.Style.SECONDARY, ns.Construct.TAG
    local cut, h = ns.Style.ComicSmall(30).cut, math.floor(S.rail.h * k + 0.5)
    T.eq(inst.Store()["health.cut"], cut, "the small look's bevel")
    T.falsy(inst.Mirrored(), "unmirrored, as 042-A draws it")
    T.truthy(f.rail.frame:IsShown(), "the name rail")
    near(f.railBox.l, math.floor(cut * k + 0.5) - math.floor(TAG.out * h + 0.5), "from the bevel, out past it", 1e-6)
    near(f.railBox.b - f.railBox.t, h, "its height", 1e-6)
    near(f.boxes.percent.px, math.min(S.value.size, S.value.share * 30) * k, "the percent's size", 0.01)
    near(f.material.bloom.alpha, 0, "no bloom")
    T.truthy(f.material.accents and f.material.accents.hatch, "the hatch")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("focus: the power lane under the body, in the resource's color", function()
    local _, ns = load({ on = "focus", focus = ally({ class = "MAGE" }) })
    local inst = ns.Player.Focus
    local f = inst.Frame()
    local g, k = f.px, f.px.k / REF
    T.truthy(f.power:IsShown(), "power, as Daylight UI's focus shows it")
    local P, C = ns.Style.SECONDARY.power, ns.Style.COMIC
    near(g.y2 - g.H, math.floor(P.gap * k + 0.5), "its gap", 1)
    near(g.P, math.floor(P.h * k + 0.5), "its height", 1)
    local st = inst.Store()
    T.eq(st["power.source"], "power", "the resource's color")
    sameColor(f.powerMat.from, C.resources.MANA[1], "on the fill")
    sameColor(f.powerMat.border.color, C.ink, "an ink edge")
    near(f.powerMat.border.size, P.rim, "its rim")
    sameColor(f.powerMat.well, C.well, "the dark well")
end)

T.test("focus: the cast lane under the power lane shows the focus's casts", function()
    local _, ns = load({ on = "focus", focus = mob() })
    local inst = ns.Player.Focus
    local f = inst.Frame()
    local Ca = inst.cast
    T.truthy(Ca, "a cast bar")
    T.truthy(Ca.Taken(), "drawn while the frame holds the focus (no piece of its own)")
    stub.units.focus.cast = { name = "Frostbolt", spellID = 116, duration = stub.Duration(3) }
    stub.FireEvent("UNIT_SPELLCAST_START", "focus", "Cast-1", 116)

    -- The bar reveals over a few frames.

    for _ = 1, 40 do
        if Ca.revealer.__scripts and Ca.revealer.__scripts.OnUpdate then stub.RunOnUpdate(Ca.revealer, 0.02) end
    end
    local cs = Ca.state
    T.truthy(Ca.holder:IsShown(), "the focus's cast shows: shown " .. tostring(cs.shown) .. " listening "
        .. tostring(cs.listening) .. " active " .. tostring(cs.active) .. " started " .. tostring(cs.started))
    local k = f.px.k / REF
    local lane = ns.Style.SECONDARY.cast
    near(Ca.bar.frame:GetHeight() * f.px.k, math.floor(lane.h * k + 0.5), "its height", 1)
    T.eq(ns.Player.Focus.Store()["castText.place"], "inside", "its texts inside")

    -- The holder reaches the bar's pad above it (its bloom and shadow), so the bar's top is the
    -- holder's top plus that pad: the lane's gap under the power lane's foot.

    local _, rel, _, _, y = Ca.holder:GetPoint(1)
    T.eq(rel, f.frame)
    local foot = f.px.y2 + f.px.P
    near(-y * f.px.k + Ca.state.at.pad, foot + math.floor(lane.gap * k + 0.5), "its gap under the power lane", 1)
    near(f.px.frameH, foot + math.floor(lane.gap * k + 0.5) + math.floor(lane.h * k + 0.5), "the frame covers it", 1)
    stub.units.focus.cast = nil
    stub.FireEvent("UNIT_SPELLCAST_STOP", "focus", "Cast-1", 116)
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("focus: dead, range and secret reads as the factory gives them", function()
    local DUI, ns = load({ on = "focus", focus = ally({ dead = true }) })
    local f = ns.Player.Focus.Frame()
    T.eq(stub.Text(f.text.percent), ns.Daylight.Text("DEAD"))
    refocus(mob({ spellRange = false }))
    stub.knownSpells[133] = true
    DUI:Set("UnitFrames", "range.spell", "133")
    ns.Player.Focus.Range()
    near(f.frame:GetAlpha(), DUI.API.GetSetting("UnitFrames", "range.alpha"), "out of range dims")
    refocus(ally({ name = stub.Secret("Briscol") }))
    stub.units.focus.health = stub.Secret(300)
    stub.FireEvent("UNIT_HEALTH", "focus")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("focus: in a fight, focus changes, casts and settings change nothing protected", function()
    local _, ns = load({ on = "focus", focus = mob() })
    local inst = ns.Player.Focus
    stub.secure = true
    stub.EnterCombat()
    local steps = {
        function() refocus(nil) end,
        function() refocus(mob({ name = "Kobold" })) end,
        function()
            stub.units.focus.cast = { name = "Shadow Bolt", spellID = 686, duration = stub.Duration(3),
                notInterruptible = true }
            stub.FireEvent("UNIT_SPELLCAST_START", "focus", "Cast-1", 686)
        end,
        function() inst.Set("hatch.color", { 0.2, 0.3, 0.4 }) end,
        function() inst.Set("w", 250 / REF) end,
    }
    for i, step in ipairs(steps) do
        local ok, err = pcall(step)
        T.truthy(ok, "step " .. i .. ": " .. tostring(err))
    end
    stub.LeaveCombat()
    stub.secure = false
    T.eq(table.concat(stub.errors, "\n"), "")
    local f = inst.Frame()
    near(f.px.W, math.floor(250 / REF * f.px.k + 0.5), "the width waited for the fight's end", 1)
end)

T.test("focus: first use stands where Daylight UI's focus stands", function()
    local DUI, ns = load({ focus = mob(), before = function() end })
    DUI.DB.Positions()["unitframes.focus"] = { 400, 100 }
    ns.mod.db.focus.enabled = true
    ns.Player.Focus.Apply()
    local home = ns.Layout.Peek("focus").home
    near(home.x, 400, "x")
    near(home.y, 100, "y")
end)

T.test("focus page: every layer it draws has its color, opacity and size, each changing and resetting", function()
    local _, ns = load({ on = "focus", focus = mob() })
    local labels, swept = W.sweep(ns, "focus", "PenUltimate UI focus")
    for _, label in ipairs({ "PenUltimate UI focus", "Width (px)", "Height (px)", "Scale %",
        "Border color", "Border opacity", "Border thickness (px)", "Bloom opacity", "Shadow opacity",
        "Health background color", "Diagonal line color", "Diagonal line opacity (%)", "Diagonal line spacing (px)", "Name rail",
        "Rail background color", "Rail border opacity (%)", "Rail border thickness (px)", "Rail name color",
        "Rail name opacity (%)", "Rail name size (px)", "Percent color", "Percent opacity (%)", "Percent size (px)",
        "Show power", "Power height (px)", "Power color", "Power fill opacity (%)", "Power background color",
        "Power border opacity (%)", "Power border thickness (px)" }) do
        T.truthy(labels[label], "a control: " .. label)
    end
    local cast = 0
    for _, tab in pairs(labels) do if tab == "Cast bar" then cast = cast + 1 end end
    T.truthy(cast >= 20, "the cast bar's own tab: " .. cast)
    T.truthy(swept >= 60, "controls swept: " .. swept)
    T.eq(table.concat(stub.errors, "\n"), "")
end)
