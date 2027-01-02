local stub = require("stub")
local W = require("tot_world")
local load, retarget, poll, mob, ally, setting = W.load, W.retarget, W.poll, W.mob, W.ally, W.setting

-- The target of target (docs/tasks/p1-tot.yaml): the unit factory on "targettarget", shipped
-- off, standing in for Daylight UI's target of target through the public me.StandIn while its
-- switch is on; one of the comic look's small frames; polled, swapped by the target's target changing.

local REF = 1.2

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function sameColor(a, b, what)
    for i = 1, 3 do near(a[i], b[i], (what or "color") .. " [" .. i .. "]", 1e-4) end
end

T.test("tot: ships off; nothing is taken and Daylight UI's target of target stays", function()
    local DUI, ns = load({ on = false, tot = ally() })
    T.eq(ns.mod.db.targettarget.enabled, false, "the module's default")
    T.falsy(ns.Player.TargetTarget.StoodIn())
    T.falsy(DUI.APIReport.StoodIn("targettarget"))
    T.eq(setting(DUI, "targettarget.enabled"), true)
    T.isnil(ns.Player.TargetTarget.Frame(), "no frame built")
    T.eq(ns.Player.TargetTarget.Why(), "the target of target is off")
end)

T.test("tot: the switch takes Daylight UI's target of target; a secure button that targets, opens the menu, pings", function()
    local DUI, ns = load({ tot = ally() })
    local inst = ns.Player.TargetTarget
    T.eq(inst.unit, "targettarget")
    T.eq(inst.description, ns.Player.UNITS.targettarget, "the factory's instance by its description")
    T.truthy(inst.StoodIn())
    T.truthy(DUI.APIReport.StoodIn("targettarget"))
    T.eq(setting(DUI, "targettarget.enabled"), false, "Daylight UI's is off")
    T.falsy(DUI.APIReport.StoodIn("target"), "the target frame is not touched")
    T.eq(setting(DUI, "target.enabled"), true)
    local f = inst.Frame()
    local b = f.frame
    T.eq(b:GetName(), "PenUltimateUITargetTargetFrame")
    T.truthy(b:IsProtected())
    T.eq(b:GetAttribute("unit"), "targettarget")
    T.eq(b:GetAttribute("*type1"), "target")
    T.eq(b:GetAttribute("*type2"), "togglemenu")
    T.eq(b:GetAttribute("ping-receiver"), true)
    T.truthy(f.clickCast, "click-casting through me.ClickCast")
    T.truthy(f.unitWatch, "the game's unit watch")
    T.truthy(b:IsShown())
    T.isnil(inst.Why())
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("tot: off gives Daylight UI's target of target back; the Target's switch is its own", function()
    local DUI, ns = load({ tot = ally(), target = true })
    T.truthy(ns.Player.Target.StoodIn())
    ns.mod.db.targettarget.enabled = false
    ns.Player.TargetTarget.Apply()
    T.eq(setting(DUI, "targettarget.enabled"), true, "given back")
    T.falsy(ns.Player.TargetTarget.Frame().frame:IsShown())
    T.isnil(ns.Player.TargetTarget.Frame().clickCast, "bindings released")
    T.truthy(ns.Player.Target.StoodIn(), "the Target stays")
end)

T.test("tot: the player switching Daylight UI's back on yields, as the Target's does", function()
    local DUI, ns = load({ tot = ally() })
    DUI:Set("UnitFrames", "targettarget.enabled", true)
    T.falsy(ns.Player.TargetTarget.StoodIn())
    T.falsy(ns.Player.TargetTarget.Frame().frame:IsShown())
    T.truthy(ns.Player.TargetTarget.Why() ~= nil, "a reason")
end)

T.test("tot: draws the compact body and nothing else", function()
    local _, ns = load({ tot = ally() })
    local inst = ns.Player.TargetTarget
    local f = inst.Frame()
    local g = f.px
    local k = g.k / REF
    T.eq(f.arch, "v2", "the shared material")
    near(g.W, math.floor(ns.TargetTarget.SIZE.w * k + 0.5), "width", 1)
    near(g.H, math.floor(ns.TargetTarget.SIZE.h * k + 0.5), "height", 1)
    T.eq(g.frameH, g.H, "no power, cast or swing below")
    T.falsy(inst.Mirrored(), "unmirrored: the bevel at the top left")
    T.truthy(f.material.side ~= "right", "the bevel on the left (MaterialPaint's default side)")
    T.eq(f.material.fillFrom, "right", "the fill from the right, as Daylight UI's target of target grows")
    T.truthy(f.health:GetReverseFill())
    T.eq(inst.Store()["health.cut"], ns.Style.ComicSmall(ns.TargetTarget.SIZE.h).cut, "the small look's bevel")
    T.falsy(f.power:IsShown(), "no power")
    for _, p in ipairs(inst.Parts()) do T.truthy(p.Veil, "no cast bar or swing timer, only how it comes and goes") end
    T.isnil(inst.cast)
    T.falsy(f.rail.frame:IsShown(), "no name rail")
    T.truthy(f.text.name:IsShown(), "the name inside the body")
    T.isnil(f.rail.crest, "no rank icon")
    T.falsy(f.text.amount:IsShown(), "no amount")
    T.falsy(f.level:IsShown(), "no level")
    for _, icon in pairs(f.status.icons) do T.falsy(icon:IsShown(), "no status icon") end
    T.falsy(inst.opts.auras, "no aura rows")
end)

T.test("tot: the name at the start inside the body; the caption above when shown", function()
    local _, ns = load({ tot = ally({ name = "Briscol" }) })
    local inst = ns.Player.TargetTarget
    T.truthy(inst.Set("caption.show", true))
    local f = inst.Frame()
    local g, k = f.px, f.px.k / REF
    local t = f.text
    T.eq(stub.Text(t.name), "Briscol")
    T.truthy(t.name:IsShown())
    T.eq(stub.Text(t.percent), "80%")
    T.truthy(t.percent:IsShown())
    local nb, pb, V = f.boxes.name, f.boxes.percent, ns.TargetTarget.TEXT.percent
    T.eq(nb.align, "LEFT")
    near(nb.x, math.floor(ns.TargetTarget.TEXT.name.inset * k + 0.5), "name inset", 1)
    T.eq(pb.align, "RIGHT")
    near(pb.x, g.W - math.floor(V.inset * k + 0.5), "percent inset", 1)
    near(nb.px, inst.Store()["name.size"] * REF * k, "name size", 0.01)
    near(pb.px, V.size * k, "percent size", 0.01)
    T.truthy(nb.top >= 0 and nb.top + nb.px <= g.H, "the name inside the body")
    T.truthy(pb.top >= 0 and pb.top + pb.px <= g.H + 1, "the percent inside the body")
    T.truthy(t.name:GetWidth() < g.W - 2 * nb.x, "the name keeps the percent's room")
    T.eq(stub.Text(t.caption), "TARGET OF TARGET")
    T.truthy(t.caption:IsShown())
    local cb = f.boxes.caption
    T.eq(cb.align, "LEFT")
    T.eq(cb.x, 0)
    near(cb.px, 8 * k, "caption size", 0.01)
    T.truthy(cb.top < 0, "the caption over the body")
    sameColor({ t.caption:GetTextColor() }, ns.Style.Hex("c8b291"), "the caption's ink")
    T.truthy(g.head > 0, "the mover's box covers the caption")
end)

T.test("tot: class pairs for players, reaction pairs for others; a secret reaction draws neutral gray", function()
    local _, ns = load({ tot = ally({ class = "DRUID" }) })
    local f = ns.Player.TargetTarget.Frame()
    sameColor(f.material.from, ns.Style.M028.classes.DRUID[1], "a player's class pair")
    local R = ns.Style.COMIC.reactions
    for _, c in ipairs({ { 2, "HOSTILE" }, { 4, "NEUTRAL" }, { 6, "FRIENDLY" } }) do
        retarget(mob({ reaction = c[1] }))
        sameColor(f.material.from, R[c[2]][1], c[2] .. " start")
        sameColor(f.material.to, R[c[2]][1], c[2] .. " flat")
        ns.Player.TargetTarget.Set("health.mode", "chromatic")
        sameColor(f.material.to, R[c[2]][2], c[2] .. " gradient's end")
        ns.Player.TargetTarget.Set("health.mode", nil)
    end
    retarget(mob({ reaction = stub.Secret(2) }))
    sameColor(f.material.from, ns.Style.NPC_NEUTRAL, "secret reaction")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("tot: the target's new target and the player's new target swap the unit; another unit's does not", function()
    local _, ns = load({ tot = ally({ name = "Briscol" }) })
    local f = ns.Player.TargetTarget.Frame()
    T.eq(stub.Text(f.text.name), "Briscol")
    stub.units.targettarget = ally({ name = "Ironfell", class = "WARRIOR" })
    stub.FireEvent("UNIT_TARGET", "party1")
    T.eq(stub.Text(f.text.name), "Briscol", "another unit's target change is not this one's")
    stub.FireEvent("UNIT_TARGET", "target")
    T.eq(stub.Text(f.text.name), "Ironfell", "UNIT_TARGET on the target")
    sameColor(f.material.from, ns.Style.M028.classes.WARRIOR[1])
    stub.units.targettarget = mob({ name = "Kobold" })
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    T.eq(stub.Text(f.text.name), "Kobold", "the player's new target")
    stub.FireEvent("UNIT_TARGET", stub.Secret("target"))
    T.eq(table.concat(stub.errors, "\n"), "", "a secret unit is never compared")
end)

T.test("tot: hidden with no target of target by the unit watch, back with one", function()
    local _, ns = load({ tot = ally() })
    local f = ns.Player.TargetTarget.Frame()
    retarget(nil)
    T.falsy(f.frame:IsShown(), "hidden")
    retarget(ally({ name = "Dawnguard", class = "PALADIN" }))
    T.truthy(f.frame:IsShown(), "back")
    T.eq(stub.Text(f.text.name), "Dawnguard")
end)

T.test("tot: the poll reads health each tick and everything each fifth; nothing reads while hidden", function()
    local _, ns = load({ tot = ally() })
    local f = ns.Player.TargetTarget.Frame()
    T.truthy(f.pollDriver, "a poll driver under the frame")
    stub.units.targettarget.health, stub.units.targettarget.pct = 300, 30
    poll(ns, 1)
    T.eq(stub.Text(f.text.percent), "30%", "health on the next read")
    stub.units.targettarget.reaction = 2
    stub.units.targettarget.isPlayer = false
    stub.units.targettarget.name = "Renamed"
    poll(ns, 5)
    T.eq(stub.Text(f.text.name), "Renamed", "a full read")
    sameColor(f.material.from, ns.Style.COMIC.reactions.HOSTILE[1], "a changed pair repaints")
    stub.units.targettarget.health, stub.units.targettarget.pct = stub.Secret(100), stub.Secret(10)
    poll(ns, 1)
    T.eq(table.concat(stub.errors, "\n"), "", "a secret health goes whole to the bar")
end)

T.test("tot: dead and ghost show as the factory gives them", function()
    local _, ns = load({ tot = ally({ dead = true }) })
    local f = ns.Player.TargetTarget.Frame()
    T.eq(stub.Text(f.text.percent), ns.Daylight.Text("DEAD"))
    retarget(ally({ ghost = true }))
    T.eq(stub.Text(f.text.percent), ns.Daylight.Text("GHOST"))
end)

T.test("tot: range dims by Daylight UI's range rows, a secret answer whole", function()
    local DUI, ns = load({ tot = mob({ spellRange = false }) })
    stub.knownSpells[133] = true
    DUI:Set("UnitFrames", "range.spell", "133")
    local inst = ns.Player.TargetTarget
    inst.Range()
    local f = inst.Frame()
    T.eq(f.range.read, "read")
    near(f.frame:GetAlpha(), DUI.API.GetSetting("UnitFrames", "range.alpha"), "out of range")
    stub.units.targettarget.spellRange = stub.Secret(true)
    inst.Range()
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("tot: in a fight, unit changes, polls and settings change nothing protected", function()
    local _, ns = load({ tot = ally() })
    local inst = ns.Player.TargetTarget
    local f = inst.Frame()
    stub.secure = true
    stub.EnterCombat()
    local steps = {
        function() retarget(nil) end,
        function() retarget(mob({ name = "Kobold" })) end,
        function() poll(ns, 6) end,
        function() inst.Set("caption.color", { 0.2, 0.3, 0.4 }) end,
        function() inst.Set("w", 150 / REF) end,
        function() stub.FireEvent("PLAYER_TARGET_CHANGED") end,
    }
    for i, step in ipairs(steps) do
        local ok, err = pcall(step)
        T.truthy(ok, "step " .. i .. ": " .. tostring(err))
    end
    T.truthy(f.frame:IsShown(), "shown by the watch")
    stub.LeaveCombat()
    stub.secure = false
    T.eq(table.concat(stub.errors, "\n"), "")
    near(f.px.W, math.floor(150 / REF * f.px.k + 0.5), "the width waited for the fight's end", 1)
end)

T.test("tot: switched on in a fight, it waits", function()
    local DUI, ns = load({ on = false, tot = ally() })
    stub.combat = true
    ns.mod.db.targettarget.enabled = true
    ns.Player.TargetTarget.Apply()
    T.eq(setting(DUI, "targettarget.enabled"), true, "nothing taken in a fight")
    stub.combat = false
    stub.FireEvent("PLAYER_REGEN_ENABLED")
    T.eq(setting(DUI, "targettarget.enabled"), false, "taken at the fight's end")
end)

T.test("tot: its reads are scanned and compare, format and do arithmetic on no secret", function()
    local scan = require("secret_scan")
    local n = 0
    for _, s in ipairs(scan.SCANS) do if s[1] == "tot" then n = n + 1 end end
    T.truthy(n >= 4, "the scans")
    T.eq(table.concat(scan.run("tot"), "\n"), "")
end)
