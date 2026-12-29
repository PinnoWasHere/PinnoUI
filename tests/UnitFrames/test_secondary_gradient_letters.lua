local stub = require("stub")
local W = require("secondary_world")
local TW = require("tot_world")
local letters = require("faded_letters")

-- A gradient on the target of target, focus and pet shows as it is picked, on the frame and in the
-- preview, with the client's letters (docs/tasks/bug-focus-power-page.yaml).

local FROM, TO = { 0.1, 0.2, 0.3 }, { 0.6, 0.5, 0.4 }

-- Each gradient text: its settings' label, its key, its string on a frame, and what shows it.
local TEXTS = {
    { "Power value", "powerText", function(f) return f.text.powerText end, { showPower = true, showPowerText = true } },
    { "Percent", "percent", function(f) return f.text.percent end, {} },
    { "Name", "name", function(f) return f.text.name end, { ["rail.on"] = false } },
    { "Rail name", "rail.name", function(f) return f.rail.name end, { ["rail.on"] = true } },
}

local function world(name)
    local _, ns
    if name == "targettarget" then
        _, ns = TW.load({ on = true, target = TW.mob({}), tot = TW.ally({}) })
    else
        _, ns = W.load({ on = name, focus = W.mob({}), pet = W.beast() })
    end
    letters.install()
    ns.Workspace.StepAhead = function() return false end
    return ns, name == "targettarget" and ns.Player.TargetTarget or name == "focus" and ns.Player.Focus or ns.Player.Pet
end

local function near3(a, b) return math.abs(a[1] - b[1]) + math.abs(a[2] - b[2]) + math.abs(a[3] - b[3]) < 0.01 end

-- Opens name's page at the section that has the control labelled label, and gives the control's o.
local function control(ns, name, label)
    ns.Workspace.Open(name)
    for _, b in ipairs(T.sections(ns.Workspace.Window())) do
        b:GetScript("OnClick")(b)
        for _, row in ipairs(ns.Workspace.Window().page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if c and c.o.label == label then return c.o end
            end
        end
    end
    error(name .. ": no control " .. label)
end

for _, name in ipairs({ "targettarget", "focus", "pet" }) do
    T.test("gradient letters: each pick on " .. name .. "'s page shows at once", function()
        local ns, inst = world(name)
        local tried = 0
        for _, t in ipairs(TEXTS) do
            local title, key, of, on = t[1], t[2], t[3], t[4]
            if not (title == "Rail name" and name == "pet") then
                for k, v in pairs(on) do inst.Set(k, v) end
                local pick = control(ns, name, title .. " color")
                local start, finish = control(ns, name, title .. " gradient start"), control(ns, name, title .. " gradient end")

                -- An end not picked follows the health colors of the unit drawn: the preview has its own.

                local function shows(from, to, what)
                    for side, I in pairs({ frame = inst, preview = ns.Workspace.PreviewOf().instance() }) do
                        local _, start0, end0 = I.TextColors(key, inst.Settings())
                        local fs = of(I.Frame())
                        local s = ns.Render.TextGradientState(fs)
                        local where = title .. ", " .. what .. ", the " .. side
                        T.truthy(s.on and s.top:IsShown(), where .. ": a gradient")
                        T.truthy(near3({ s.top:GetTextColor() }, from or start0), where .. ": its start")
                        T.truthy(near3({ fs:GetTextColor() }, to or end0), where .. ": its end")
                    end
                end
                pick.set("class")
                shows(nil, nil, "Gradient picked")
                start.set(FROM)
                shows(FROM, nil, "a start picked")
                finish.set(TO)
                shows(FROM, TO, "an end picked")
                start.reset.run()
                shows(nil, TO, "the start reset")
                tried = tried + 1
            end
        end
        T.truthy(tried >= 3, "texts tried: " .. tried)
        T.eq(table.concat(stub.errors, "\n"), "")
    end)
end

T.test("gradient letters: a secret power value takes a new color whole", function()
    local ns, inst = world("focus")
    inst.Set("showPowerText", true)
    inst.Set("powerText.source", "class")
    stub.units.focus.power = stub.Secret(30)
    stub.FireEvent("UNIT_POWER_FREQUENT", "focus", "RAGE")
    inst.Set("powerText.from", FROM)
    local t = inst.Frame().text.powerText
    local s = ns.Render.TextGradientState(t)
    T.truthy(near3({ s.top:GetTextColor() }, FROM), "the start")
    T.eq(stub.Text(s.top), stub.Text(t), "the same text")
    T.eq(stub.secretArgErrors or 0, 0, "no secret refused")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("gradient letters: a color that stays is not built again", function()
    local ns, inst = world("focus")
    inst.Set("showPowerText", true)
    inst.Set("powerText.source", "class")
    local top = ns.Render.TextGradientState(inst.Frame().text.powerText).top
    local cleared, set = 0, top.SetText
    top.SetText = function(self, v)
        if v == "" then cleared = cleared + 1 end
        return set(self, v)
    end
    inst.Colors()
    T.eq(cleared, 0, "the same color")
    inst.Set("powerText.from", FROM)
    T.truthy(cleared > 0, "a new one")
end)
