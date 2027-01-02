local stub = require("stub")
local W = require("secondary_world")
local TW = require("tot_world")
local load, refocus, mob, ally, beast = W.load, W.refocus, W.mob, W.ally, W.beast

-- Codex's first review of the secondary frames (docs/tasks/p2-secondary.yaml, fix pass 1;
-- temp/reviews/p2-secondary-round1.md): each finding's reproduction, written before its fix.

local REF = 1.2

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function sameColor(a, b, what)
    for i = 1, 3 do near(a[i], b[i], (what or "color") .. " [" .. i .. "]", 1e-4) end
end

-- A secondary instance's world: name "targettarget", "focus" or "pet", set(DUI) run before its
-- switch turns on, on false to leave it off.
local function world(name, set, on)
    local DUI, ns
    if name == "targettarget" then
        DUI, ns = TW.load({ on = false, tot = ally() })
    elseif name == "focus" then
        DUI, ns = load({ focus = mob() })
    else
        DUI, ns = load({ pet = beast() })
    end
    if set then set(DUI, ns) end
    if on ~= false then
        ns.mod.db[name].enabled = true
        local inst = name == "targettarget" and ns.Player.TargetTarget or name == "focus" and ns.Player.Focus
            or ns.Player.Pet
        inst.Apply()
    end
    local inst = name == "targettarget" and ns.Player.TargetTarget or name == "focus" and ns.Player.Focus or ns.Player.Pet
    return DUI, ns, inst
end

local function setting(DUI, path) return DUI.API.GetSetting("UnitFrames", path) end

-- == B1: each unit's fill grows from Daylight UI's own end ==

-- Daylight UI's slant per unit (Units.lua ns.SPECS): the fill grows from the right when the slant
-- is "left", unless reversed (UnitFrames.lua 2240-2245).
local SLANT = { targettarget = "left", focus = "right", pet = "right" }

local function expected(name, reverse)
    return ((SLANT[name] == "left") ~= reverse) and "right" or "left"
end

local function sameDirection(ns, inst, want, what)
    local f = inst.Frame()
    local right = want == "right"
    T.eq(f.material.fillFrom, want, what .. ": the body's fill")
    T.eq(f.health:GetReverseFill() == true, right, what .. ": the health bar")
    local p = f.predict
    T.eq(p.heals:GetReverseFill() == true, right, what .. ": incoming heals")
    T.eq(p.absorbs:GetReverseFill() == true, right, what .. ": absorbs")
    T.eq(p.healAbsorbs:GetReverseFill() == true, not right, what .. ": heal absorbs grow back from the fill's edge")
    if f.powerMat then T.eq(f.powerMat.fillFrom, want, what .. ": the power lane") end
    T.truthy(f.material.side ~= "right", what .. ": the bevel stays on the left")
end

T.test("fix1 B1: each unit fills from Daylight UI's own end, both reversals, health to power together", function()
    for _, name in ipairs({ "targettarget", "focus", "pet" }) do
        for _, reverse in ipairs({ false, true }) do
            local _, ns, inst = world(name, function(DUI)
                DUI:Set("UnitFrames", name .. ".reverseFill", reverse)
            end)
            sameDirection(ns, inst, expected(name, reverse), name .. " reverse " .. tostring(reverse))
        end
    end
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("fix1 B1: a reversal while it shows repaints at once; the Player and Target keep theirs", function()
    for _, name in ipairs({ "targettarget", "focus", "pet" }) do
        local DUI, ns, inst = world(name)
        sameDirection(ns, inst, expected(name, false), name .. " before")
        DUI:Set("UnitFrames", name .. ".reverseFill", true)
        sameDirection(ns, inst, expected(name, true), name .. " after")
        T.eq(setting(DUI, name .. ".reverseFill"), true, "PenUltimate UI wrote nothing back")
    end
    local DUI, ns = TW.load({ on = false, tot = ally(), target = true })
    T.eq(ns.Player.Target.Frame().material.fillFrom, "right", "the Target's mirrored body")
    DUI:Set("UnitFrames", "target.reverseFill", true)
    T.eq(ns.Player.Target.Frame().material.fillFrom, "right", "the Target ignores the setting, as before")
end)

-- == B2: the focus cast bar only where Daylight UI's leaves with the frame ==

local function cast(name)
    stub.units.focus.cast = { name = name or "Frostbolt", spellID = 116, duration = stub.Duration(3),
        notInterruptible = true }
    stub.FireEvent("UNIT_SPELLCAST_START", "focus", "Cast-1", 116)
end

local function settle(Ca)
    for _ = 1, 40 do
        if Ca.revealer.__scripts and Ca.revealer.__scripts.OnUpdate then stub.RunOnUpdate(Ca.revealer, 0.02) end
    end
end

-- Each Daylight UI configuration of the review's matrix: whether PenUltimate UI's bar draws.
local MATRIX = {
    { "attached to power", {}, true },
    { "free", { ["focusCastbar.at"] = "free" }, false },
    { "above", { ["focusCastbar.at"] = "above" }, false },
    { "below", { ["focusCastbar.at"] = "below" }, false },
    { "slide", { ["focusCastbar.at"] = "slide" }, false },
    { "attached, power hidden", { ["focus.showPower"] = false }, false },
    { "cast bar disabled", { ["focusCastbar.enabled"] = false }, false },
}

T.test("fix1 B2: the focus's cast bar draws only while Daylight UI's would leave with the frame", function()
    for _, row in ipairs(MATRIX) do
        local _, _, inst = world("focus", function(DUI)
            for path, v in pairs(row[2]) do DUI:Set("UnitFrames", path, v) end
        end)
        local Ca = inst.cast
        cast()
        settle(Ca)
        T.eq(Ca.Taken() == true, row[3], row[1] .. ": drawn")
        T.eq(Ca.holder:IsShown() == true, row[3], row[1] .. ": shown")
    end
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("fix1 B2: a placement change during a cast hands the bar over and back; off restores Daylight UI's", function()
    local DUI, ns, inst = world("focus")
    local Ca = inst.cast
    cast("Shadow Bolt Volley")
    settle(Ca)
    T.truthy(Ca.holder:IsShown(), "drawn inside the frame")
    DUI:Set("UnitFrames", "focusCastbar.at", "below")
    T.falsy(Ca.Taken(), "Daylight UI's bar stays below the frame")
    T.falsy(Ca.holder:IsShown(), "PenUltimate UI's drops the cast mid-cast")
    DUI:Set("UnitFrames", "focusCastbar.at", "power")
    settle(Ca)
    T.truthy(Ca.Taken())
    T.truthy(Ca.holder:IsShown(), "back inside: the cast in progress shows")
    DUI:Set("UnitFrames", "focusCastbar.enabled", false)
    T.falsy(Ca.holder:IsShown(), "disabled: none")
    DUI:Set("UnitFrames", "focusCastbar.enabled", true)
    settle(Ca)
    T.truthy(Ca.holder:IsShown(), "enabled again")
    ns.mod.db.focus.enabled = false
    inst.Apply()
    T.falsy(Ca.holder:IsShown(), "off: nothing of PenUltimate UI's")
    T.eq(setting(DUI, "focus.enabled"), true, "Daylight UI's focus back")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == B3: Focus aggro as Daylight UI's focus shows it ==

local function strokeColor(f) return f.aggro.strokes and f.aggro.strokes.colors.matBorder end

T.test("fix1 B3: the focus shows aggro and, grouped, close-to-pulling; swap and combat end clear it", function()
    local DUI, ns, inst = world("focus")
    local f = inst.Frame()
    local S = ns.Style.SECONDARY.aggro
    T.truthy(f.aggro, "an aggro stroke")
    T.eq(inst.Store().showThreat, true, "on, as Daylight UI's focus")
    stub.units.focus.threat = 3
    stub.FireEvent("UNIT_THREAT_SITUATION_UPDATE", "player")
    T.truthy(f.aggro.layer:IsShown(), "aggro")
    sameColor(strokeColor(f), S.color, "red")
    stub.units.focus.threat = 1
    stub.FireEvent("UNIT_THREAT_LIST_UPDATE", "focus")
    T.falsy(f.aggro.layer:IsShown(), "alone, close to pulling shows nothing")
    stub.inGroup = true
    stub.FireEvent("UNIT_THREAT_LIST_UPDATE", "focus")
    T.truthy(f.aggro.layer:IsShown(), "grouped: close to pulling")
    sameColor(strokeColor(f), S.warn, "gold")
    refocus(mob({ name = "Kobold" }))
    T.falsy(f.aggro.layer:IsShown(), "a new focus starts clear")
    stub.units.focus.threat = 2
    stub.FireEvent("UNIT_THREAT_SITUATION_UPDATE", "player")
    T.truthy(f.aggro.layer:IsShown())
    stub.units.focus.threat = nil
    stub.FireEvent("PLAYER_REGEN_ENABLED")
    T.falsy(f.aggro.layer:IsShown(), "combat's end clears it")
    stub.inGroup = false
    DUI:Set("UnitFrames", "focus.showThreat", false)
    stub.units.focus.threat = 3
    stub.FireEvent("UNIT_THREAT_SITUATION_UPDATE", "player")
    T.falsy(f.aggro.layer:IsShown(), "Daylight UI's focus threat off: none")
    T.truthy(inst.Set("showThreat", true))
    T.truthy(f.aggro.layer:IsShown(), "PenUltimate UI's own choice wins")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("fix1 B3: secret threat answers are never compared; Daylight UI's plain level, else the secret flag", function()
    local _, _, inst = world("focus")
    local f = inst.Frame()
    stub.units.focus.threat = 3
    local was, wasPlain = _G.UnitDetailedThreatSituation, _G.UnitThreatSituation
    _G.UnitDetailedThreatSituation = function() return stub.Secret(true), stub.Secret(3), stub.Secret(100) end
    stub.FireEvent("UNIT_THREAT_SITUATION_UPDATE", "player")
    T.truthy(f.aggro.layer:IsShown(), "plain state 3 through Daylight UI's level: aggro")
    _G.UnitThreatSituation = function() return stub.Secret(3) end
    stub.FireEvent("UNIT_THREAT_SITUATION_UPDATE", "player")
    T.truthy(f.aggro.layer:IsShown(), "only the secret flag: the stroke takes it whole")
    _G.UnitDetailedThreatSituation, _G.UnitThreatSituation = was, wasPlain
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("fix1 B3: the focus's threat reads are scanned and compare, format and do arithmetic on no secret", function()
    local scan = require("secret_scan")
    T.eq(table.concat(scan.run("focus"), "\n"), "")
end)

-- == B4: Daylight UI's own unit settings, PenUltimate UI's explicit values first ==

T.test("fix1 B4: native choices made before the switch are followed on a fresh profile", function()
    local _, ns, inst = world("focus", function(DUI)
        DUI:Set("UnitFrames", "focus.showPower", false)
        DUI:Set("UnitFrames", "focus.showName", false)
        DUI:Set("UnitFrames", "focus.healthText", "value")
        DUI:Set("UnitFrames", "focus.predictHeals", false)
        DUI:Set("UnitFrames", "focus.predictAbsorbs", false)
    end)
    local f, st = inst.Frame(), inst.Store()
    T.falsy(f.power:IsShown(), "focus.showPower false: no power")
    T.falsy(f.rail.name:IsShown() and st["rail.name.on"] ~= false, "focus.showName false: no rail name")
    local text = stub.Text(f.text.percent)
    T.truthy(text ~= nil and not text:find("%%"), "focus.healthText value: " .. tostring(text))
    T.eq(st.predictHeals, false)
    T.eq(st.predictAbsorbs, false)
    T.isnil(rawget(st, "showPower"), "nothing written into PenUltimate UI's store")

    local _, _, pet = world("pet", function(DUI)
        DUI:Set("UnitFrames", "pet.showPower", false)
        DUI:Set("UnitFrames", "pet.happiness", false)
    end)
    T.falsy(pet.Frame().power:IsShown(), "pet.showPower false")
    T.eq(pet.Store()["happiness.on"], false, "pet.happiness false")

    local _, _, tot = world("targettarget", function(DUI) DUI:Set("UnitFrames", "targettarget.showPower", true) end)
    T.truthy(tot.Frame().power:IsShown(), "targettarget.showPower true: power")

    local _, _, focus2 = world("focus", function(DUI) DUI:Set("UnitFrames", "focus.showPowerText", true) end)
    T.truthy(focus2.Frame().text.powerText:IsShown(), "focus.showPowerText true: the power value")
end)

T.test("fix1 B4: an explicit PenUltimate UI value wins, false and 0 kept; a change while shown follows; nothing written", function()
    local DUI, _, inst = world("focus", function(DUI, ns)
        DUI:Set("UnitFrames", "focus.showPower", false)
        local s = ns.Layout.Store("focus")
        s.showPower, s.predictHeals = true, false
    end)
    local f = inst.Frame()
    T.truthy(f.power:IsShown(), "PenUltimate UI's true over Daylight UI's false")
    DUI:Set("UnitFrames", "focus.predictHeals", true)
    T.eq(inst.Store().predictHeals, false, "PenUltimate UI's false over Daylight UI's true")
    T.truthy(inst.Reset("showPower"))
    T.falsy(f.power:IsShown(), "reset: follows Daylight UI again")
    DUI:Set("UnitFrames", "focus.showPower", true)
    T.truthy(f.power:IsShown(), "a change in Daylight UI shows at once")
    DUI:Set("UnitFrames", "focus.showName", false)
    T.falsy(f.rail.name:IsShown(), "the rail name follows showName")
    T.eq(setting(DUI, "focus.showPower"), true, "Daylight UI's value is its own")
    T.eq(setting(DUI, "focus.predictHeals"), true)
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == B5: an existing target of target profile keeps its visible name and caption ==

T.test("fix1 B5: saved showName and name.* style the rail name until rail.name.* is set", function()
    local _, ns, inst = world("targettarget", function(_, ns)
        local s = ns.Layout.Store("targettarget")
        s.showName = false
    end)
    T.falsy(inst.Frame().rail.name:IsShown() and inst.Store()["rail.name.on"] ~= false, "saved showName false: no name")

    local _, _, tot = world("targettarget", function(_, ns)
        local s = ns.Layout.Store("targettarget")
        s["name.alpha"], s["name.size"], s["name.source"], s["name.custom"] = 0, 15.5 / REF, "custom", { 0.2, 0.4, 0.6 }
    end)
    local st = tot.Store()
    near(st["rail.name.alpha"], 0, "saved name.alpha 0")
    near(st["rail.name.size"], 15.5, "saved name.size, in px")
    T.eq(st["rail.name.source"], "custom")
    sameColor(st["rail.name.custom"], { 0.2, 0.4, 0.6 }, "saved name color")
    T.truthy(tot.Set("rail.name.alpha", 0.5))
    near(tot.Store()["rail.name.alpha"], 0.5, "an explicit rail value wins")
end)

T.test("fix1 B5: a saved caption sits clear above the rail, inside the mover's head room", function()
    local _, _, inst = world("targettarget", function(_, ns)
        local s = ns.Layout.Store("targettarget")
        s["caption.show"], s["rail.on"] = true, true
    end)
    local f = inst.Frame()
    T.truthy(f.text.caption:IsShown())
    T.truthy(f.railBox, "the rail drawn")
    local cb = f.boxes.caption
    local bottom = cb.top + cb.px
    T.truthy(bottom <= f.railBox.t, "the caption's text ends above the rail's top: " .. bottom .. " vs " .. f.railBox.t)
    T.truthy(f.px.head >= -cb.top - 1, "the head room covers it: " .. f.px.head .. " vs " .. -cb.top)
end)

-- == B6: the prediction rows on each page, reaching the drawn segments ==

T.test("fix1 B6: every secondary page has the prediction rows; colors and opacities reach the segments", function()
    for _, name in ipairs({ "targettarget", "focus", "pet" }) do
        local _, ns, inst = world(name)
        local found = {}
        W.visit(ns, name, function(c) if c.o.label then found[c.o.label] = c end end)
        for _, label in ipairs({ "Show incoming heals", "Show absorbs", "Prediction colors", "Incoming heal look",
            "Incoming heals", "Incoming heals opacity", "Your heals", "Your heals opacity", "Absorbs",
            "Absorbs opacity", "Overshield", "Overshield opacity", "Heal absorbs", "Heal absorbs opacity" }) do
            T.truthy(found[label], name .. ": " .. label)
        end
        local p = inst.Frame().predict
        for i, pair in ipairs({ { "absorbs", p.absorbs }, { "overshield", p.over }, { "healAbsorbs", p.healAbsorbs } }) do
            local color = { 0.1 * i, 0.45, 0.92 }
            T.truthy(inst.Set("predict." .. pair[1], color))
            T.truthy(inst.Set("predict." .. pair[1] .. "Alpha", 0.12 * i))
            local r, g, b, a = pair[2].segment.stripes:GetVertexColor()
            near(r, color[1], name .. " " .. pair[1] .. " r", 1e-4)
            near(b, color[3], name .. " " .. pair[1] .. " b", 1e-4)
            near(a, 0.12 * i, name .. " " .. pair[1] .. " alpha", 1e-4)
        end
    end
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == B7: the happiness cue never takes a click ==

T.test("fix1 B7: the happiness cue over the body takes the pointer for its tooltip, never a click", function()
    _G.HasPetUI = function() return true, true end
    _G.C_PetInfo = { GetPetHappiness = function() return 3, 100, 0 end }
    local _, _, inst = world("pet")
    T.truthy(inst.Set("happiness.x", 20))
    T.truthy(inst.Set("happiness.alpha", 0))
    local cue
    for _, p in ipairs(inst.Parts()) do if p.Cue then cue = p.Cue() end end
    T.truthy(cue, "the cue")
    T.falsy(cue:IsMouseClickEnabled(), "clicks pass to the secure button")
    T.truthy(cue:IsMouseMotionEnabled(), "the tooltip still answers the pointer")
end)

-- == C1: a refused mover gives Daylight UI's frame back ==

T.test("fix1 C1: the focus and pet give Daylight UI's frame back when their mover is refused", function()
    for _, name in ipairs({ "focus", "pet" }) do
        local DUI, ns, inst = world(name, function(_, ns)
            local real = ns.me.RegisterMover
            ns.me.RegisterMover = function(frame, key, ...)
                if key == name then return false end
                return real(frame, key, ...)
            end
        end)
        T.falsy(inst.StoodIn(), name .. ": nothing held")
        T.eq(setting(DUI, name .. ".enabled"), true, name .. ": Daylight UI's frame back")
        T.truthy(inst.Why() ~= nil, name .. ": a reason")
        local f = inst.Frame()
        T.falsy(f and f.frame:IsShown(), name .. ": PenUltimate UI's hidden")
    end
end)

-- == C2: Reset position rests while the mover is locked ==

T.test("fix1 C2: a locked focus or pet mover keeps its saved spot; the control rests", function()
    for _, name in ipairs({ "focus", "pet" }) do
        local DUI, ns, inst = world(name)
        local key = "plugin.PenUltimateUI." .. name
        DUI.DB.Positions()[key] = { 123, -45 }
        DUI.DB.General().frameLocks = { [key] = true }
        local reset
        W.visit(ns, name, function(c)
            local label = c.o.label or c.text and c.text:GetText()
            if label == "Reset position" then reset = c end
        end)
        T.truthy(reset, name .. ": the control")
        T.truthy(reset.o.disabled(), name .. ": it rests while locked")
        T.falsy(inst.ResetPart("position"), name .. ": the reset refused")
        local saved = DUI.DB.Positions()[key]
        T.truthy(saved and saved[1] == 123 and saved[2] == -45, name .. ": the spot kept")
        DUI.DB.General().frameLocks = {}
    end
end)

-- == C3: narrow frames keep their words apart ==

T.test("fix1 C3: a dead pet's name leaves the state word its room with the percent off", function()
    local _, ns, inst = world("pet", function(_, ns)
        local s = ns.Layout.Store("pet")
        s.w, s.showPercent = 100 / REF, false
    end)
    stub.units.pet.dead = true
    stub.units.pet.health = 0
    stub.FireEvent("UNIT_HEALTH", "pet")
    local f = inst.Frame()
    local k = f.px.k
    T.eq(stub.Text(f.text.percent), ns.Daylight.Text("DEAD"))
    local inset = math.floor(ns.Style.SECONDARY.name.inset * k / REF + 0.5)
    local nameW = f.text.name:GetWidth() * k
    local room = inst.PercentRoom(inst.Store(), k)
    T.truthy(room > 0, "room kept for the word")
    near(nameW, f.px.W - 2 * inset - room, "the name ends where the word's room starts", 1)
end)

T.test("fix1 C3: the focus's cast label stops short of the clock in both formats", function()
    for _, format in ipairs({ "left", "total" }) do
        local _, _, inst = world("focus", function(_, ns)
            local s = ns.Layout.Store("focus")
            s.w, s["castTime.format"] = 100 / REF, format
        end)
        local Ca = inst.cast
        cast("Shadow Bolt Volley")
        settle(Ca)
        local b = Ca.bar
        local W = b.frame:GetWidth()
        local label = b.label:GetWidth()
        T.truthy(label > 0 and label < W * 0.8, format .. ": the label is bounded: " .. label .. " of " .. W)
        T.falsy(b.label:CanWordWrap(), format .. ": one line")
    end
end)

-- == C4: the focus page changes only the focus ==

T.test("fix1 C4: the focus page leaves Daylight UI's shared cast cues to their shared pages", function()
    local DUI, ns = world("focus")
    local labels = {}
    W.visit(ns, "focus", function(c) if c.o.label then labels[c.o.label] = c end end)
    local flash = DUI.API.SettingInfo("UnitFrames", "casts.flash")
    local ticks = DUI.API.SettingInfo("UnitFrames", "casts.channelTicks")
    T.isnil(labels[flash and flash.label or "Show interrupts"], "no interrupt flash control")
    T.isnil(labels[ticks and ticks.label or "Channel ticks"], "no channel ticks control")

    -- The focus's bar names who interrupted and wears the color of an interrupt on cooldown, so those rows are here.

    for _, name in ipairs({ "Show who interrupted", "Interrupt colors" }) do
        T.truthy(labels[name], name)
        labels[name] = nil
    end
    for _, c in pairs(labels) do T.falsy(c.o.daylight, "a Daylight UI row on the focus page: " .. tostring(c.o.label)) end
end)
