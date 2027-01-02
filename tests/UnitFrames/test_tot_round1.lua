local stub = require("stub")
local W = require("tot_world")
local TW = require("target_world")
local ally, mob, poll = W.ally, W.mob, W.poll

-- Codex's first review of the target of target (docs/tasks/p1-tot.yaml corrections.round1):
-- the dock at Daylight UI's master scale, the page's fill opacity, gradient text colors and its
-- resets, the poll's rate, a class that turns secret, the shared baseline and the percent's room,
-- no UNIT_COMBAT, and a missing Movers.Locked.

local REF = 1.2
local KEY = "plugin.PenUltimateUI.targettarget"
local TARGET = "plugin.PenUltimateUI.target"

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

-- The target world with Daylight UI's General master scale set before PenUltimate UI loads, the Target
-- and the target of target on.
local function scaled(master)
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = { name = "Pinno", class = "MAGE", isPlayer = true, health = 620, maxHealth = 1000,
            pct = 62, mana = 300, maxMana = 500, powerType = 0, powerToken = "MANA", level = 60,
            guid = "Player-1-0000TEST" }, target = TW.mob(), targettarget = ally() })
        stub.SetScreen(5120, 1440, 0.64)
    end, after = function(DUI) DUI.DB.General().scale = master end })
    ns.mod.db.target.enabled = true
    ns.Player.Target.Apply()
    ns.mod.db.targettarget.enabled = true
    ns.Player.TargetTarget.Apply()
    return DUI, ns
end

-- A frame as drawn: its left, top, right and bottom in UIParent units, from its anchor and size.
local function drawn(frame)
    local p, _, rp, x, y = frame:GetPoint(1)
    T.eq(p, "CENTER")
    T.eq(rp, "CENTER")
    local r = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local cx, cy, w, h = x * r, y * r, frame:GetWidth() * r, frame:GetHeight() * r
    return cx - w / 2, cy + h / 2, cx + w / 2, cy - h / 2
end

T.test("tot round 1: at every master scale the dock drawn is the dock reported, beside the Target", function()
    for _, master in ipairs({ 1, 1.25, 0.8 }) do
        local _, ns = scaled(master)
        local tl, tt, tr = drawn(ns.Player.Target.Frame().frame)
        local l, t = drawn(ns.Player.TargetTarget.Frame().frame)
        local x, y = ns.TargetTarget.Offset()
        near(x, 380, master .. ": X reported", 1e-6)
        near(y, 3, master .. ": Y reported", 1e-6)
        near((l - tl) * REF / master, x, master .. ": X drawn", 1e-6)
        near((tt - t) * REF / master, y, master .. ": Y drawn", 1e-6)
        T.truthy(l > tr, master .. ": clear of the Target's right edge, " .. l .. " vs " .. tr)

        -- X and Y move it to the spot they report, to the pixel.

        T.truthy(ns.TargetTarget.SetOffset(420, 10))
        l, t = drawn(ns.Player.TargetTarget.Frame().frame)
        x, y = ns.TargetTarget.Offset()
        near(x, 420, master .. ": X set", 1)
        near((l - tl) * REF / master, x, master .. ": X set drawn", 1e-6)
        near((tt - t) * REF / master, y, master .. ": Y set drawn", 1e-6)
    end
end)

-- == The page ==

local function controls(ns)
    local out = {}
    ns.Workspace.Open("targettarget")
    local win = ns.Workspace.Window()
    for _, b in ipairs(T.sections(win)) do
        b:GetScript("OnClick")(b)
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                local label = c and (c.o.label or c.text and c.text:GetText())
                if label then out[type(label) == "function" and label() or label] = c end
            end
        end
    end
    return out
end

T.test("tot round 1: the Health tab has the fill's opacity", function()
    local _, ns = W.load({ tot = ally() })
    local inst = ns.Player.TargetTarget
    local c = controls(ns)["Health fill opacity (%)"]
    T.truthy(c, "a control for the fill's opacity")
    T.truthy(c.o.reset.isDefault())
    c.o.set(0)
    T.eq(inst.Store()["health.alpha"], 0)
    T.falsy(c.o.reset.isDefault())
    c.o.reset.run()
    T.eq(inst.Store()["health.alpha"], 1)
    ns.Workspace.Close()
end)

T.test("tot round 1: name and percent colors are Solid or Gradient, each end its own, drawn", function()
    local _, ns = W.load({ tot = ally() })
    local inst = ns.Player.TargetTarget
    local c = controls(ns)
    for _, t in ipairs({ "Name", "Percent" }) do
        local key = t:lower()
        local pick, from, to = c[t .. " color"], c[t .. " gradient start"], c[t .. " gradient end"]
        T.truthy(pick and from and to and c[t .. " solid color"], t .. ": the color dropdown and three pickers")
        T.eq(pick.o.get(), "custom", t .. ": Solid by default")
        T.truthy(from.o.disabled(), t .. ": the ends rest while Solid")
        pick.o.set("class")
        T.eq(inst.Store()[key .. ".source"], "class", t .. ": Gradient")
        T.falsy(from.o.disabled())
        T.truthy(c[t .. " solid color"].o.disabled(), t .. ": the Solid picker rests while Gradient")
        from.o.set({ 0.1, 0.2, 0.3 })
        to.o.set({ 0.7, 0.6, 0.5 })
        local tw = ns.Render.TextTwin(inst.Frame().text[key])
        T.truthy(tw.on, t .. ": drawn as a gradient")
        local r, g, b = tw.top:GetTextColor()
        near(r, 0.1, t .. " start r", 1e-4) near(g, 0.2, "g", 1e-4) near(b, 0.3, "b", 1e-4)
        from.o.reset.run()
        T.truthy(from.o.reset.isDefault(), t .. ": the start follows the pair again")
        pick.o.reset.run()
        T.eq(pick.o.get(), "custom", t .. ": back to Solid")
    end
    ns.Workspace.Close()
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("tot round 1: Reset X resets X only, Reset Y Y only", function()
    local _, ns = W.load({ tot = ally(), target = true })
    local TT = ns.TargetTarget
    T.truthy(TT.SetOffset(400, -12))
    local c = controls(ns)
    c["X from target (px)"].o.reset.run()
    local x, y = TT.Offset()
    near(x, 380, "X back on the dock", 1)
    near(y, -12, "Y kept", 1)
    TT.SetOffset(400, -12)
    c["Y below target's top (px)"].o.reset.run()
    x, y = TT.Offset()
    near(x, 400, "X kept", 1)
    near(y, 3, "Y back on the dock", 1)
    ns.Workspace.Close()
end)

T.test("tot round 1: a mover locked in unlock mode is not moved or reset by hand", function()
    local DUI, ns = W.load({ tot = ally(), target = true })
    local TT, inst = ns.TargetTarget, ns.Player.TargetTarget
    T.truthy(TT.SetOffset(400, -12))
    local c = controls(ns)
    DUI.DB.General().frameLocks = { [KEY] = true }
    local was = DUI.DB.Positions()[KEY]
    T.falsy(TT.SetOffset(10, 10), "a move refused")
    T.falsy(inst.ResetPart("position"), "a reset refused")
    T.eq(DUI.DB.Positions()[KEY], was, "its spot kept")
    T.truthy(c["X from target (px)"].o.disabled(), "X rests")
    T.truthy(c["Reset position"].o.disabled(), "Reset position rests")
    DUI.DB.General().frameLocks = {}
    ns.Workspace.Close()
end)

T.test("tot round 1: Reset position docks it beside where the Target stands now", function()
    local DUI, ns = W.load({ tot = ally(), target = true })
    local TT, inst = ns.TargetTarget, ns.Player.TargetTarget
    T.truthy(TT.SetOffset(400, -12))
    DUI.DB.Positions()[TARGET] = { 100, -200 }
    T.truthy(inst.ResetPart("position"))
    T.isnil(DUI.DB.Positions()[KEY], "no saved spot: it stands on its home")
    x, y = TT.Offset()
    near(x, 380, "X from the moved Target", 1e-6)
    near(y, 3, "Y from the moved Target", 1e-6)
    local home = ns.Layout.Peek("targettarget").home
    local _, _, _, px, py = inst.Frame().frame:GetPoint(1)
    local r = inst.Frame().frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    near(px * r, home.x, "drawn on the new home x", 1e-6)
    near(py * r, home.y, "drawn on the new home y", 1e-6)
end)

T.test("tot round 1: the poll keeps time past each read: 100 reads in 600 frames of 1/60 s", function()
    local _, ns = W.load({ tot = ally() })
    local inst = ns.Player.TargetTarget
    local real, n = inst.Poll, 0
    inst.Poll = function() n = n + 1 end
    for _ = 1, 600 do stub.RunOnUpdate(inst.Frame().pollDriver, 1 / 60) end
    inst.Poll = real
    T.eq(n, 100)
end)

T.test("tot round 1: a class missing then secret is never cached: the dark fallback at the next full read", function()
    local _, ns = W.load({ tot = ally() })
    local inst = ns.Player.TargetTarget
    local f = inst.Frame()
    stub.units.targettarget.class = nil
    poll(ns, 5)
    T.eq(f.material.mode, inst.Store()["health.mode"], "a missing class: the fill as set")
    stub.units.targettarget.class = stub.Secret("MAGE")
    poll(ns, 5)
    local polled = f.material.mode
    inst.Colors()
    T.eq(f.material.mode, "flat", "a repaint draws the dark fallback flat")
    T.eq(polled, "flat", "the poll drew the dark fallback at once")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("tot round 1: name and percent keep their baselines' shares at every height", function()
    local _, ns = W.load({ tot = ally({ name = "Abcdefghijklmnopqrstuvwxyz Abcdefghijklmnop" }) })
    local inst = ns.Player.TargetTarget
    T.truthy(inst.Set("rail.on", false))
    local f = inst.Frame()
    for _, h in ipairs({ 21, 40, 12 }) do
        T.truthy(inst.Set("h", h / REF))
        local nb, pb = f.boxes.name, f.boxes.percent
        local asc = ns.Style.UNIT.ascent
        near(nb.top + asc * nb.px, f.px.H * ns.TargetTarget.TEXT.name.fraction, "the name on its share at height " .. h, 1e-6)
        near(pb.top + asc * pb.px, f.px.H * ns.TargetTarget.TEXT.percent.fraction, "the percent on its share at height " .. h, 1e-6)
    end
end)

-- A measure that grows with the font's size, so a large percent takes more room.
local function sized(fs)
    local _, size = fs:GetFont()
    return #fs:GetText() * (size or 10) * 0.6
end

T.test("tot round 1: the name leaves the room of the percent's widest text at its size", function()
    local _, ns = W.load({ tot = ally({ name = "Abcdefghijklmnopqrstuvwxyz Abcdefghijklmnop" }) })
    local inst = ns.Player.TargetTarget
    local f = inst.Frame()
    stub.measure = sized
    local ok, err = pcall(function()
        for _, size in ipairs({ 11, 18 }) do
            T.truthy(inst.Set("percent.size", size / REF))
            local st, g = inst.Store(), f.px
            local nb, pb = f.boxes.name, f.boxes.percent
            local nameW = f.text.name:GetWidth() / ns.Geometry.Px(f.frame, 1)
            local widest = 0
            for _, s in ipairs({ "100%", ns.Daylight.Text("OFFLINE"), ns.Daylight.Text("GHOST"),
                ns.Daylight.Text("DEAD") }) do
                widest = math.max(widest, ns.Render.RailWidth(f.rail, st["percent.font"], pb.px, st["percent.outline"], s))
            end
            T.truthy(nb.x + nameW <= pb.x - widest + 1e-6, size .. " px: the name ends at " .. (nb.x + nameW)
                .. ", the widest percent starts at " .. (pb.x - widest) .. " of " .. g.W)
        end
    end)
    stub.measure = nil
    if not ok then error(err, 0) end
end)

T.test("tot round 1: no UNIT_COMBAT for the target of target", function()
    local _, ns = W.load({ tot = ally() })
    local f = ns.Player.TargetTarget.Frame()
    T.isnil(f.combatWatch, "no combat watch")
    T.falsy(f.combat:IsEventRegistered("UNIT_COMBAT"), "UNIT_COMBAT not registered")
end)

T.test("tot round 1: without Movers.Locked nothing is moved and no guarded error is logged", function()
    local DUI, ns = W.load({ tot = ally() })
    local locked = DUI.Movers.Locked
    DUI.Movers.Locked = nil
    local was = DUI.DB.Positions()[KEY]
    T.falsy(ns.TargetTarget.SetOffset(400, 10), "refused")
    T.eq(DUI.DB.Positions()[KEY], was)
    DUI.Movers.Locked = locked
    T.eq(table.concat(stub.errors, "\n"), "")
end)
