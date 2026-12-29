require("former_look").Use()
-- The Target's threat, threat percent, damage over time and animated heals (docs/tasks/target-extras.yaml): what shows, by
-- Daylight UI's rule and settings, where it stands, and with the values the client hides.
local stub = require("stub")
local W = require("target_world")
local G = require("party_world")
local Rects = require("parity")

local function threat(status, scaled) stub.units.target.threatList = status and { player = { status = status, scaled = scaled, raw = scaled, value = 1 } } or nil end
local function tell() stub.FireEvent("UNIT_THREAT_LIST_UPDATE", "target") end
local function same(a, b) return a and b and math.abs(a[1] - b[1]) + math.abs(a[2] - b[2]) + math.abs(a[3] - b[3]) < 1e-6 end
local function meet(a, b)
    local rect = Rects.Solver()
    local p, q = rect(a), rect(b)
    if not (p and q) then return false end
    return math.min(p[2], q[2]) - math.max(p[1], q[1]) > 0.01 and math.min(p[3], q[3]) - math.max(p[4], q[4]) > 0.01
end
local function stand(f)
    f.frame:ClearAllPoints()
    f.frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 600, -400)
end
-- What Daylight UI counts on the target: left, the damage, or nil.
local function dots(DUI, left)
    DUI.Dots.Left = function(unit) return unit == "target" and left or nil end
    DUI.Fire("DotsChanged", DUI.Dots.KeyOf("target"))
end

local function clean()
    stub.inGroup = nil
    T.eq(table.concat(stub.errors, "\n"), "")
end

T.test("target extras: the outline is red on aggro, orange near it in a group, and only this unit's events are read", function()
    local _, ns = W.load({ target = W.mob() })
    local I = ns.Player.Target
    local f, st = I.Frame(), I.Settings()
    T.falsy(f.aggro.layer:IsShown(), "no threat")
    threat(3, 100)
    stub.FireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate4")
    T.falsy(f.aggro.layer:IsShown(), "another mob's list says nothing of it")
    tell()
    T.truthy(f.aggro.layer:IsShown())
    T.truthy(same(f.aggro.strokes.colors.matBorder, st["aggro.color"]))
    threat(0, 85)
    stub.FireEvent("UNIT_THREAT_SITUATION_UPDATE", "player")
    T.falsy(f.aggro.layer:IsShown(), "alone, near pulling is nothing")
    stub.inGroup = true
    tell()
    T.truthy(f.aggro.layer:IsShown(), "80% of the pull")
    T.truthy(same(f.aggro.strokes.colors.matBorder, st["aggro.warn"]))
    T.truthy(ns.Daylight.SetSetting("UnitFrames", "target.showThreat", false))
    T.falsy(f.aggro.layer:IsShown(), "Daylight UI's switch")
    T.falsy(I.signals.Tag():IsShown(), "and the tag's with it")
    ns.Daylight.SetSetting("UnitFrames", "target.showThreat", true)
    T.truthy(f.aggro.layer:IsShown())
    W.retarget(W.mob({ name = "Kobold", guid = "Creature-0-1-1-1-2-0000KOBOLD" }))
    T.falsy(f.aggro.layer:IsShown(), "a new target starts clear")
    clean()
end)

T.test("target extras: the outline's colors stand apart from every reaction, rank and dispel color", function()
    local _, ns = W.load({ target = W.mob() })
    local S = ns.Style
    local function far(a, b) return math.max(math.abs(a[1] - b[1]), math.abs(a[2] - b[2]), math.abs(a[3] - b[3])) > 0.15 end
    local others = {}
    for name, r in pairs(S.RANKS) do others[name] = r.edge end
    for name, c in pairs(S.AURA.dispel) do others[name] = c end
    for _, r in ipairs({ 2, 4, 5 }) do others["reaction " .. r] = S.UnitPair(S.ReactionKey(r))()[1] end
    for name, c in pairs(others) do
        T.truthy(far(S.TARGET_SIGNALS.aggro.color, c), "aggro and " .. name)
        T.truthy(far(S.TARGET_SIGNALS.aggro.warn, c), "close to pulling and " .. name)
    end
end)

T.test("target extras: the percent shows in a group or with a pet, by Daylight UI's settings", function()
    local _, ns = W.load({ target = W.mob() })
    local I = ns.Player.Target
    local tag, st = I.signals.Tag(), I.Settings()
    local function set(key, v) T.truthy(ns.Daylight.SetSetting("UnitFrames", "target." .. key, v), key) end
    local function ink() return { tag.text:GetTextColor() } end
    threat(1, 92.6)
    tell()
    T.falsy(tag:IsShown(), "alone there is nobody to pull it from")
    stub.inGroup = true
    tell()
    T.truthy(tag:IsShown())
    T.eq(stub.Text(tag.text), "93%")
    T.truthy(same(ink(), st["aggro.warn"]), "orange near the pull")
    threat(3, 100)
    tell()
    T.truthy(same(ink(), st["aggro.color"]), "red on you")
    set("threatTagColor", "white")
    T.truthy(same(ink(), ns.Style.PANEL.text))
    set("threatTagColor", "accent")
    T.truthy(same(ink(), ns.Style.Accent()), "the accent is the class color")
    local w = tag:GetWidth()
    set("threatTagWidth", 60)
    T.near(tag:GetWidth() - w, 24, 1.01)
    set("threatTagHeight", 30)
    T.near(tag:GetHeight(), 30, 0.51)
    set("threatTagBox", false)
    T.falsy(tag.housing.well:IsShown(), "the number alone")
    T.truthy(tag:IsShown())
    set("threatTag", false)
    T.falsy(tag:IsShown())
    set("threatTag", true)
    T.truthy(tag:IsShown(), "and back at once")
    threat(nil)
    tell()
    T.falsy(tag:IsShown(), "off its list")
    clean()
end)

T.test("target extras: a boss's hidden numbers go to the client whole, in white", function()
    local _, ns = W.load({ target = W.mob() })
    local I = ns.Player.Target
    local f, tag = I.Frame(), I.signals.Tag()
    stub.inGroup = true
    local was, plain = _G.UnitDetailedThreatSituation, _G.UnitThreatSituation
    _G.UnitDetailedThreatSituation = function() return stub.Secret(true), stub.Secret(3), stub.Secret(100) end
    _G.UnitThreatSituation = function() return stub.Secret(3) end
    tell()
    _G.UnitDetailedThreatSituation, _G.UnitThreatSituation = was, plain
    T.truthy(f.aggro.layer:IsShown(), "the client draws the outline from its own answer")
    T.truthy(tag:IsShown())
    T.eq(stub.Text(tag.text), "100%")
    T.truthy(same({ tag.text:GetTextColor() }, ns.Style.PANEL.text))
    clean()
end)

T.test("target extras: the tag is clear of the rails, the amount, the flag, the level and the portrait", function()
    local DUI, ns = W.load({ target = W.ally({ name = "Marshalbriscolofstormwind" }) })
    local I = ns.Player.Target
    local f, tag = I.Frame(), I.signals.Tag()
    stand(f)
    stub.inGroup, stub.units.target.pvp, stub.units.target.leader = true, true, true
    threat(3, 100)
    I.Set("showAmount", true)
    stub.FireEvent("UNIT_FACTION", "target")
    tell()
    dots(DUI, 900)
    T.truthy(f.status.icons.pvp:IsShown() and I.signals.Skull():IsShown(), "a flag and a skull to be clear of")
    local function clear(when)
        T.truthy(tag:IsShown(), when)
        for name, r in pairs({ body = f.health, rail = f.rail.frame, rank = f.rankRail.frame, flag = f.status.icons.pvp, crown = f.status.icons.leader,
            amount = f.text.amount, skull = I.signals.Skull() }) do
            T.falsy(meet(tag, r), when .. ": over the " .. name)
        end
    end
    clear("as it comes")
    T.falsy(meet(I.signals.Skull(), f.status.icons.leader), "the skull past the crown")
    I.Set("rail.on", false)
    I.Set("showLevel", true)
    stub.units.target.pvp = false
    stub.FireEvent("UNIT_FACTION", "target")
    T.truthy(f.level:IsShown(), "the level beside the body")
    T.falsy(meet(tag, f.level), "over the level")
    I.Set("rail.on", true)
    stub.units.target.pvp = true
    stub.FireEvent("UNIT_FACTION", "target")
    ns.Daylight.SetOwn("portraits.enabled", true)
    for _, side in ipairs({ "left", "right" }) do
        ns.Daylight.SetOwn("portraits.targetSide", side)
        local spot = I.PortraitSpot()
        T.eq(spot.side, side)
        T.falsy(meet(tag, spot.box), side .. " portrait")
        T.falsy(meet(tag, f.status.icons.pvp), side .. " portrait: over the flag")
        T.falsy(meet(tag, f.health), side .. " portrait: over the body")
        T.truthy(meet(I.signals.Skull(), spot.box), "the skull on the " .. side .. " portrait")
    end
    clean()
end)

T.test("target extras: on its own the tag stands on a mover of PinnoUI's and shows with the frame", function()
    local _, ns = W.load({ target = W.mob() })
    local I = ns.Player.Target
    local f, tag = I.Frame(), I.signals.Tag()
    stub.inGroup = true
    threat(3, 100)
    tell()
    T.eq(tag:GetParent(), f.frame)
    ns.Daylight.SetSetting("UnitFrames", "target.threatTagAt", "free")
    local holder = I.signals.Holder()
    T.eq(tag:GetParent(), holder)
    T.truthy(holder:IsShown() and tag:IsShown())
    I.FadePaint(f.frame, 0.4)
    T.near(stub.Plain(holder:GetAlpha()), 0.4, 1e-6, "it fades with the frame")
    local wide = tag:GetWidth()
    T.truthy(ns.Daylight.Mover.SetPieceScale(ns.Layout.MoverKey(ns.TargetSignals.MOVER), 1.5))
    T.near(holder:GetScale(), ns.Layout.MoverScale(ns.TargetSignals.MOVER), 1e-6)
    T.near(tag:GetWidth(), wide, 1.01)
    f.frame:Hide()
    T.falsy(holder:IsShown(), "no target, no tag")
    f.frame:Show()
    T.truthy(holder:IsShown())
    ns.Daylight.SetSetting("UnitFrames", "target.threatTagAt", "frame")
    T.eq(tag:GetParent(), f.frame, "back on the frame")
    T.falsy(holder:IsShown())
    ns.Daylight.SetSetting("UnitFrames", "target.threatTagAt", "free")
    ns.mod.db.target.enabled = false
    I.Apply()
    T.falsy(holder:IsShown(), "gone with the frame")
    clean()
end)

T.test("target extras: the shade covers the health your spells still take, and the skull shows once they kill", function()
    local DUI, ns = W.load({ target = W.mob({ health = 64, maxHealth = 100 }) })
    local I = ns.Player.Target
    local f, veil, skull = I.Frame(), I.signals.Veil(), I.signals.Skull()
    stand(f)
    T.falsy(veil:IsShown() or skull:IsShown(), "nothing on it")
    dots(DUI, 20)
    T.truthy(veil:IsShown() and skull:IsShown())
    T.eq(stub.Plain((select(2, veil.bar:GetMinMaxValues()))), 100, "of its most health")
    T.eq(veil.bar:GetValue(), 20)
    T.eq(stub.Plain((select(2, skull.bar:GetMinMaxValues()))), 64, "of its health now")
    T.eq(skull.bar:GetValue(), 20)

    -- The Target's fill grows from the right, so the shade hangs from its left edge and grows right.

    local p, rel, rp = veil.bar:GetPoint(1)
    T.eq(p .. " " .. rp, "TOPLEFT TOPLEFT")
    T.eq(rel, f.health:GetStatusBarTexture())
    T.falsy(veil.bar:GetReverseFill())
    T.eq(select(3, veil.edge:GetPoint(1)), "TOPRIGHT", "the line where the damage stops")
    T.truthy(veil:DoesClipChildren() and skull:DoesClipChildren())
    T.eq(skull.icon.icon, "kill", "the cut-out skull")

    -- Its bar's end stands at the window's far side at its health, and far short of the window before.

    stub.units.target.health = 20
    stub.FireEvent("UNIT_HEALTH", "target")
    T.eq(stub.Plain((select(2, skull.bar:GetMinMaxValues()))), 20)
    T.truthy(meet(skull.icon, skull), "in sight")
    stub.units.target.health = 40
    stub.FireEvent("UNIT_HEALTH", "target")
    T.falsy(meet(skull.icon, skull), "out of the window")
    DUI.Dots.Left = function() return 33 end
    DUI.Fire("DotsChanged", "another mob")
    T.eq(veil.bar:GetValue(), 20, "another mob's say nothing of it")
    stub.units.target.dead, stub.units.target.health = true, 0
    stub.FireEvent("UNIT_HEALTH", "target")
    T.falsy(veil:IsShown() or skull:IsShown(), "dead")
    stub.units.target.dead, stub.units.target.health = nil, 64
    stub.FireEvent("UNIT_HEALTH", "target")
    T.truthy(veil:IsShown())
    dots(DUI, nil)
    T.falsy(veil:IsShown() or skull:IsShown(), "run out")
    clean()
end)

T.test("target extras: the shade glides to a new amount on one target and starts at once on another", function()
    local DUI, ns = W.load({ target = W.mob({ health = 64, maxHealth = 100 }) })
    local I = ns.Player.Target
    dots(DUI, 20)
    local veil, how = I.signals.Veil(), nil
    hooksecurefunc(veil.bar, "SetValue", function(_, _, glide) how = glide end)
    dots(DUI, 12)
    T.eq(how, Enum.StatusBarInterpolation.ExponentialEaseOut, "a tick")
    I.signals.Swap()
    T.isnil(how, "another unit's")
    clean()
end)

T.test("target extras: a health the client hides goes to the bars whole", function()
    local DUI, ns = W.load({ target = W.mob() })
    local I = ns.Player.Target
    dots(DUI, 20)
    stub.units.target.health, stub.units.target.maxHealth = stub.Secret(64), stub.Secret(100)
    stub.FireEvent("UNIT_HEALTH", "target")
    T.eq(stub.Plain((select(2, I.signals.Skull().bar:GetMinMaxValues()))), 64)
    T.truthy(I.signals.Veil():IsShown())
    clean()
end)

T.test("target extras: Daylight UI's switches and colors, and its watch on your casts only while wanted", function()
    local DUI, ns = W.load({ target = W.mob(), on = false })
    local seen, want = {}, DUI.Dots.Want
    DUI.Dots.Want = function(who, on)
        if who == "pinnoui" then seen[#seen + 1] = tostring(on) end
        return want(who, on)
    end
    ns.mod.db.target.enabled = true
    local I, D = ns.Player.Target, ns.Daylight
    I.Apply()
    dots(DUI, 20)
    local veil, skull = I.signals.Veil(), I.signals.Skull()
    D.SetSetting("UnitFrames", "target.dotTint", false)
    T.falsy(veil:IsShown())
    T.truthy(skull:IsShown())
    D.SetSetting("UnitFrames", "target.dotSkull", false)
    T.falsy(skull:IsShown())
    D.SetSetting("UnitFrames", "target.dotTint", true)
    T.truthy(veil:IsShown())
    DUI:Set("UnitFrames", "colors.dotTint", { 0.2, 0.4, 0.6, 0.8 })
    T.eq(table.concat({ veil.shade:GetVertexColor() }, " "), "0.2 0.4 0.6 0.8", "Daylight UI's shade until one is picked here")
    T.truthy(I.Set("dots.alpha", 0.3))
    T.near((select(4, veil.shade:GetVertexColor())), 0.3, 1e-6)
    ns.mod.db.target.enabled = false
    I.Apply()
    T.eq(table.concat(seen, " "), "true false true false")
    clean()
end)

T.test("target extras: with no count of Daylight UI's the frame draws as before", function()
    local DUI, ns = W.load({ target = W.mob() })
    local I, was = ns.Player.Target, DUI.Dots
    dots(DUI, 20)
    DUI.Dots = nil
    I.Layout()
    I.signals.Told("any")
    DUI.Dots = was
    T.falsy(I.signals.Veil():IsShown() or I.signals.Skull():IsShown())
    T.truthy(I.Frame().frame:IsShown())
    clean()
end)

-- == The heal looks on a mirrored body ==

-- Every piece the look of f shows, by name, as { left, right, top, bottom } from its body's middle and top.
local function pieces(f)
    local k, rect, out = f.predict.lookParts, Rects.Solver(), {}
    local body = rect(f.health)
    local mid = (body[1] + body[2]) / 2
    for name, t in pairs({ fade = k.fit.fade, line = k.line, glow = k.glow, spill = k.spill, arrows = k.arrows, room = k.room, tipRoom = k.tipRoom }) do
        if t:IsVisible() then
            local r = rect(t)
            out[name] = { r[1] - mid, r[2] - mid, r[3] - body[3], r[4] - body[3] }
        end
    end
    return out
end

T.test("target extras: Glow tip and Flow on a body that fills from the right are the exact mirror", function()
    local DUI, ns = G.Load()
    stub.HealCalc()
    local tile = ns.Party.Tile(1)
    tile.opts.button:ClearAllPoints()
    tile.opts.button:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 300, -300)
    stub.units.party1.incoming = 90000
    local f = tile.Frame()
    for look, names in pairs({ glow = { "fade", "line", "glow", "spill", "room", "tipRoom" }, flow = { "line", "arrows" } }) do
        ns.Party.Set("predict.look", look)
        local seen = {}
        for _, from in ipairs({ "left", "right" }) do
            ns.Party.Set("fillFrom", from)
            stub.FireEvent("UNIT_HEAL_PREDICTION", "party1")
            T.eq(f.predict.lookParts and f.predict.lookParts.look, look, "drawn with the fill from the " .. from)
            seen[from] = pieces(f)
        end
        for _, name in ipairs(names) do
            local a, b = seen.left[name], seen.right[name]
            T.truthy(a and b, look .. ": " .. name .. " drawn")
            for i, want in ipairs({ -a[2], -a[1], a[3], a[4] }) do T.near(b[i], want, 0.01, look .. ": " .. name .. " " .. i) end
        end
        local k = f.predict.lookParts
        if look == "flow" then
            T.eq(k.arrows:GetTexture(), DUI.MEDIA .. "heal-flow-l.png")
            T.eq((k.arrows.drift:GetAnimations():GetOffset()), 1, "drifting left, toward where the health will land")
        else
            T.eq((k.glow:GetTexCoord()), 1, "the tip's light turned")
            T.truthy(seen.right.tipRoom[1] < seen.right.room[1] - 1, "the tip may run out past the full end")
        end
    end
    T.eq(table.concat(stub.errors, "\n"), "")
    G.Clean()
end)

T.test("target extras: the Target, Party and Raid follow Daylight UI's incoming heal look until one is picked", function()
    local DUI, ns = W.load({ target = W.mob() })
    DUI:Set("UnitFrames", "colors.healStyle", "glow")
    local I = ns.Player.Target
    T.eq(I.Frame().predict.lookParts.look, "glow")
    T.truthy(I.Set("predict.look", "flow"))
    T.eq(I.Frame().predict.lookParts.look, "flow")
    T.eq(ns.Party.Settings()["predict.look"], "daylight")
    T.eq(ns.Raid.Settings(10)["predict.look"], "daylight")
end)

-- == The page ==

T.test("target extras: the section holds every setting the signals draw from, once, and its preview shows each", function()
    local _, ns = W.load({ target = W.mob() })
    local seen, want = {}, {}
    local real = ns.Workspace.Consumed
    ns.Workspace.Consumed = function(_, path) seen[#seen + 1] = path end
    local function own(_, key) seen[#seen + 1] = key end
    ns.WorkspaceSignals.Rows({ color = own, amount = own, opacity = own })
    ns.Workspace.Consumed = real
    for key in pairs(ns.TargetSignals.SETTINGS) do want[#want + 1] = "target." .. key end
    want[#want + 1] = "target.showThreat"
    local t = ns.Player.Tables(ns.Player.UNITS.target)
    for key, group in pairs(t.group) do if group == "extras" or group == "aggro" then want[#want + 1] = key end end
    table.sort(seen)
    table.sort(want)
    T.eq(table.concat(seen, "\n"), table.concat(want, "\n"))

    ns.Workspace.Open("target")
    local I = ns.WorkspacePlayer.Target.Preview()
    T.falsy(I.signals.Tag():IsShown() or I.signals.Veil():IsShown() or I.Frame().aggro.layer:IsShown(), "the other sections stay calm")
    for _, b in ipairs(T.sections(ns.Workspace.Window())) do
        if b.text:GetText() == "Threat and damage" then b:GetScript("OnClick")(b) end
    end
    stub.RunTimers()
    local set = ns.Workspace.Window().inputs.health.o.set
    local st = I.Settings()
    local function shows(level, text, kills)
        T.truthy(same(I.Frame().aggro.strokes.colors.matBorder, st[level]), level)
        T.eq(stub.Text(I.signals.Tag().text), text)
        T.truthy(I.signals.Veil():IsVisible(), "the shade")
        local s = I.signals.Skull().bar
        T.eq(s:GetValue() >= select(2, s:GetMinMaxValues()), kills, text .. ": the skull")
    end
    set("full")
    shows("aggro.warn", "86%", false)
    set("combat")
    shows("aggro.color", "100%", false)
    set("low")
    shows("aggro.color", "100%", true)
    ns.Workspace.Close()
    clean()
end)
