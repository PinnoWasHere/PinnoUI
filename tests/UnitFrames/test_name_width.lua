local stub = require("stub")
local SW = require("secondary_world")
local TW = require("tot_world")

-- Maximum name width on the Focus, Pet and target of target (D15, docs/tasks/name-width.yaml).
-- Its default is the frame's free rail room at the body's own width and bevels; a value the
-- player sets draws exactly as set, past the body, and survives other settings and a reload.

local REF = 1.2
local LONG = string.rep("Abcdefghijklmnopqrstuvwxyz", 4)

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

-- The rail's px for a maxWidth m (reference px) on frame f: the chrome (the name's place in, its
-- pad, the bevel) and the name's box.
local function railPx(ns, f, m, places)
    local k, name, cut = f.px.k / REF, (places or ns.Secondary.RAIL).name, ns.Style.SECONDARY.rail.cut
    return math.floor(name.x * k + 0.5) + math.floor(name.pad * k + 0.5) + math.floor(cut * k + 0.5) + math.floor(m * k)
end

-- How far frame f's rail stands out past the body's start, in px.
local function out(ns, f) return math.floor(ns.Construct.TAG.out * f.railBox.geo.h + 0.5) end

T.test("name width: the defaults are each frame's free rail room at its default size", function()
    local _, ns = SW.load({})
    local R, IR = ns.Style.SECONDARY.rail, ns.Style.IDENTITY_RAIL
    local function room(inst, w, name, cut)
        local st = inst.Store()
        near(st.w * REF, w, "the body's default width")
        T.truthy(st["health.cut"] > 0, "a bevel, where the rail starts")
        return w - st["health.cut"] - (name.x + name.pad + cut)
    end
    T.eq(ns.Player.Focus.Store()["rail.maxWidth"], room(ns.Player.Focus, 210, ns.Secondary.LEVEL_RAIL.name, R.cut),
        "focus: the body less its bevel and the chrome, the level's place in it")
    T.eq(ns.Player.TargetTarget.Store()["rail.maxWidth"], room(ns.Player.TargetTarget, ns.TargetTarget.SIZE.w, ns.Secondary.RAIL.name, R.cut),
        "tot: the body less its bevel and the chrome")
    T.eq(ns.Player.Pet.Store()["rail.maxWidth"], room(ns.Player.Pet, 148, IR.name, IR.cut), "pet: with the identity rail's chrome")
    T.eq(ns.Player.Target.Store()["rail.maxWidth"], IR.name.max, "the Target keeps the identity rail's")
end)

T.test("name width: a long name at the defaults runs to the body's far end and not past it", function()
    for _, scale in ipairs({ 1, 0.8, 0.64, 0.5333 }) do
        local function screen() stub.SetScreen(5120, 1440, scale) end
        local _, ns = TW.load({ rail = true, tot = TW.ally({ name = LONG }), before = screen })
        local f = ns.Player.TargetTarget.Frame()
        near(f.railBox.r + out(ns, f), f.px.W, "tot at " .. scale .. ": the rail's end", 2)
        T.truthy(f.railBox.r <= f.px.W, "tot at " .. scale .. ": the rail ends at " .. f.railBox.r .. ", the body at " .. f.px.W)

        local _, ns2 = SW.load({ on = "focus", focus = SW.ally({ name = LONG }), before = screen })
        local g = ns2.Player.Focus.Frame()
        near(g.railBox.r + out(ns2, g), g.px.W, "focus at " .. scale .. ": the rail's end", 2)
        T.truthy(g.railBox.r <= g.px.W, "focus at " .. scale .. ": the rail ends at " .. g.railBox.r .. ", the body at " .. g.px.W)
    end
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("name width: untouched, a long name's rail ends with the body at every body width and bevel", function()
    local CW = require("carriers_world")
    local frames = {
        { "tot", function(screen)
            local _, ns = TW.load({ rail = true, tot = TW.ally({ name = LONG }), before = screen })
            return ns.Player.TargetTarget, ns
        end },
        { "focus", function(screen)
            local _, ns = SW.load({ on = "focus", focus = SW.ally({ name = LONG }), before = screen })
            return ns.Player.Focus, ns
        end },
        { "PvP frame", function(screen)
            local _, ns = CW.load({ units = 1, before = screen })
            stub.units.arena1.name = LONG
            return ns.Player.Arena, ns
        end },
    }
    if os.getenv("PENULTIMATEUI_GAME") == "retail" then frames[#frames] = nil end      -- Daylight UI's arena frames stay on retail
    local bad = {}
    for _, fr in ipairs(frames) do
        for _, scale in ipairs({ 1, 0.64 }) do
            local inst, ns = fr[2](function() stub.SetScreen(5120, 1440, scale) end)
            for _, c in ipairs({ { 102.5, 7 }, { 200, 7 }, { 102.5, 0 }, { 102.5, 10 } }) do
                inst.Set("w", c[1])
                inst.Set("health.cut", c[2])
                inst.Refresh()
                local f = inst.Frame()
                local over = f.railBox.r + out(ns, f) - f.px.W
                if over > 1 or over < -3 then
                    bad[#bad + 1] = ("%s at %s, w %s, bevel %s: the rail ends %s px from the body's end"):format(fr[1], scale, c[1], c[2], over)
                end
            end
        end
    end
    T.eq(table.concat(bad, "\n"), "")
end)

T.test("name width: a set value draws as set, past the body, and no other setting rewrites it", function()
    local _, ns = TW.load({ rail = true, tot = TW.ally({ name = LONG }) })
    local inst = ns.Player.TargetTarget
    local f = inst.Frame()
    T.truthy(inst.Set("rail.maxWidth", 400))
    near(f.railBox.r - f.railBox.l, railPx(ns, f, 400), "the rail is the set 400 wide", 1)
    T.truthy(f.railBox.r > f.px.W, "past the body's end")

    -- A narrower body, a bigger name and a wider bevel leave the set width as it is.

    T.truthy(inst.Set("w", 90 / REF))
    T.truthy(inst.Set("rail.name.size", 14))
    T.truthy(inst.Set("health.cut", 10))
    T.eq(inst.Store()["rail.maxWidth"], 400, "the stored value")
    near(f.railBox.r - f.railBox.l, railPx(ns, f, 400), "still drawn 400 wide", 1)

    -- A set value under the default narrows the box as set.

    T.truthy(inst.Set("rail.maxWidth", 30))
    near(f.railBox.r - f.railBox.l, railPx(ns, f, 30), "drawn 30 wide", 1)
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("name width: the focus draws a set value as set", function()
    local _, ns = SW.load({ on = "focus", focus = SW.ally({ name = LONG }) })
    local inst = ns.Player.Focus
    local f = inst.Frame()
    T.truthy(inst.Set("rail.maxWidth", 500))
    near(f.railBox.r - f.railBox.l, railPx(ns, f, 500, ns.Secondary.LEVEL_RAIL), "the rail is the set 500 wide", 1)
    T.truthy(f.railBox.r > f.px.W, "past the body's end")
    T.truthy(inst.Set("w", 120 / REF))
    near(f.railBox.r - f.railBox.l, railPx(ns, f, 500, ns.Secondary.LEVEL_RAIL), "a narrower body leaves it", 1)
end)

T.test("name width: a saved value survives a reload and draws as set from the first build", function()
    local _, ns = TW.load({ on = false, rail = true, tot = TW.ally({ name = LONG }) })
    local s = ns.Layout.Store("targettarget")
    s["rail.maxWidth"] = 350
    ns.mod.db.targettarget.enabled = true
    ns.Player.TargetTarget.Apply()
    local f = ns.Player.TargetTarget.Frame()
    T.eq(ns.Player.TargetTarget.Store()["rail.maxWidth"], 350)
    near(f.railBox.r - f.railBox.l, railPx(ns, f, 350), "drawn 350 wide on the first build", 1)
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("name width: the settings call it Maximum name width", function()
    local _, ns = SW.load({})
    local seen = {}
    SW.visit(ns, "targettarget", function(c) if c.o.label then seen[c.o.label] = true end end)
    T.truthy(seen["Maximum name width (px)"], "tot")
    T.falsy(seen["Rail name's widest (px)"], "the old label is gone")
    seen = {}
    SW.visit(ns, "focus", function(c) if c.o.label then seen[c.o.label] = true end end)
    T.truthy(seen["Maximum name width (px)"], "focus")
end)
