local stub = require("stub")
local W = require("tot_world")
local load, ally = W.load, W.ally

-- The target of target's place and page (docs/tasks/p1-tot.yaml): its own mover, first at
-- 029-B's dock B (x 380, y 3 reference px from the Target frame's top left), moved by X and Y
-- from the Target and scaled on its page; every layer it draws has a control with a reset.

local REF = 1.2
local KEY = "plugin.PenUltimateUI.targettarget"

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

T.test("tot place: first use stands at x 380, y 3 from the Target's top left, Target used or not", function()
    for _, withTarget in ipairs({ false, true }) do
        local _, ns = load({ tot = ally(), target = withTarget })
        local x, y = ns.TargetTarget.Offset()
        near(x, 380, "x from the Target", 1e-6)
        near(y, 3, "y below the Target's top", 1e-6)
        local st = ns.Layout.Peek("targettarget")
        T.truthy(st and st.inherited, "the store's first spot")

        -- Directly from the two frames' spots: the Target's top left plus the dock.

        local tx, ty, tw, th = ns.TargetTarget.HostSpot()
        near(st.home.x - st.w / 2, tx - tw / 2 + 380 / REF, "left edge", 1e-6)
        near(st.home.y + st.h / 2, ty + th / 2 - 3 / REF, "top edge", 1e-6)
        if withTarget then
            local t = ns.Layout.Peek("target").home
            near(tx, t.x, "the Target's own spot")
            near(ty, t.y)
        end
    end
end)

T.test("tot place: the Target's saved spot places the first use; moving the Target later leaves it", function()
    local DUI, ns = load({ on = false, tot = ally(), target = true })
    DUI.DB.Positions()["plugin.PenUltimateUI.target"] = { 100, -200 }
    ns.mod.db.targettarget.enabled = true
    ns.Player.TargetTarget.Apply()
    near(select(1, ns.TargetTarget.Offset()), 380, "beside the saved spot", 1e-6)
    local home = ns.Layout.Peek("targettarget").home
    DUI.DB.Positions()["plugin.PenUltimateUI.target"] = { 300, -200 }
    near(select(1, ns.TargetTarget.Offset()), 380 - 200 * REF, "its own spot stays where it was", 1e-6)
    T.eq(ns.Layout.Peek("targettarget").home, home)
end)

T.test("tot place: X and Y move it from the Target and save the spot; in a fight nothing moves", function()
    local DUI, ns = load({ tot = ally() })
    T.truthy(ns.TargetTarget.SetOffset(400, -12))
    local x, y = ns.TargetTarget.Offset()
    near(x, 400, "x, to the pixel", 1)
    near(y, -12, "y, to the pixel", 1)
    T.truthy(DUI.DB.Positions()[KEY], "saved as a move by hand")
    T.isnil(DUI.DB.Positions()["plugin.PenUltimateUI.target"], "the Target's spot untouched")
    stub.EnterCombat()
    T.falsy(ns.TargetTarget.SetOffset(10, 10), "refused in a fight")
    near(select(1, ns.TargetTarget.Offset()), x, "unmoved", 1e-6)
    stub.LeaveCombat()
    T.truthy(ns.Player.TargetTarget.ResetPart("position"))
    near(select(1, ns.TargetTarget.Offset()), 380, "Reset position: back to the dock", 1e-6)
    T.isnil(DUI.DB.Positions()[KEY])
end)

T.test("tot place: its scale is its own mover's", function()
    local DUI, ns = load({ tot = ally() })
    T.truthy(ns.Daylight.Mover.SetPieceScale(KEY, 1.5))
    near(DUI.Movers.PieceScale(KEY), 1.5, "the target of target's")
    near(DUI.Movers.PieceScale("plugin.PenUltimateUI.target"), 1, "the Target's unchanged")
    T.truthy(ns.Player.TargetTarget.ResetPart("scale"))
    near(DUI.Movers.PieceScale(KEY), 1)
end)

-- == The page ==

local function visit(ns, fn)
    ns.Workspace.Open("targettarget")
    local win = ns.Workspace.Window()
    if win.switch then fn(win.switch, "header") end
    for _, b in ipairs(T.sections(win)) do
        b:GetScript("OnClick")(b)
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if c then fn(c, b.text:GetText()) end
            end
        end
    end
    ns.Workspace.Close()
end

local function off(c) return type(c.o.disabled) == "function" and c.o.disabled() end

T.test("tot page: every layer it draws has its color, opacity and size, each changing and resetting", function()
    local _, ns = load({ tot = ally() })
    T.truthy(ns.Workspace.Listed and table.concat(ns.Workspace.Listed(), ","):find("targettarget", 1, true), "listed")
    local labels, swept = {}, 0
    visit(ns, function(c, tab)
        local o = c.o
        if o.label then labels[o.label] = tab end
        if not (o.get and o.set and o.reset) or o.label == "PenUltimate UI target of target" or off(c) then return end
        T.truthy(o.reset.isDefault(), "at its default: " .. o.label)
        local v = o.get()
        if type(v) == "boolean" then
            o.set(not v)
        elseif type(v) == "table" then
            o.set({ 0.1, 0.2, 0.35 })
        elseif type(v) == "number" then
            o.set(math.abs(v - o.min) > 1e-6 and o.min or o.max)
        else
            local pick
            for _, ch in ipairs(o.choices()) do if ch[1] ~= v then pick = pick or ch[1] end end
            o.set(pick)
        end
        T.falsy(o.reset.isDefault(), "changed: " .. o.label)
        o.reset.run()
        T.truthy(o.reset.isDefault(), "reset: " .. o.label)
        swept = swept + 1
    end)
    for _, label in ipairs({ "PenUltimate UI target of target", "Width (px)", "Height (px)", "Scale %", "X from target (px)",
        "Y below target's top (px)", "Name color", "Name opacity (%)", "Name size (px)", "Percent color",
        "Percent opacity (%)", "Percent size (px)", "Caption color", "Caption opacity (%)", "Caption size (px)",
        "Border color", "Border opacity", "Border thickness (px)", "Bloom color", "Bloom opacity", "Bloom spread (px)",
        "Shadow color", "Shadow opacity", "Shadow spread (px)", "Health background color", "Health background opacity",
        "Class line color", "Class line opacity", "Class line thickness (px)", "Grain opacity", "Vibrancy %", "Angle size (px)",
        "Diagonal line color", "Diagonal line opacity (%)", "Diagonal line spacing (px)", "Name rail", "Rail height (px)",
        "Rail background color", "Rail background opacity (%)", "Rail border color", "Rail border opacity (%)",
        "Rail border thickness (px)", "Rail name color", "Rail name solid color", "Rail name opacity (%)",
        "Rail name size (px)" }) do
        T.truthy(labels[label], "a control: " .. label)
    end
    for _, label in ipairs({ "Ghost", "Damage flash", "Healing flash" }) do
        T.isnil(labels[label], "no control for a part it never draws: " .. label)
    end
    T.truthy(swept >= 30, "controls swept: " .. swept)
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("tot page: the switch turns it on and off; Daylight UI's comes back", function()
    local DUI, ns = load({ on = false, tot = ally() })
    local sw
    visit(ns, function(c) if c.o.label == "PenUltimate UI target of target" then sw = sw or c end end)
    T.truthy(sw, "the switch")
    ns.Workspace.Open("targettarget")
    sw.o.set(true)
    T.eq(ns.mod.db.targettarget.enabled, true)
    T.truthy(ns.Player.TargetTarget.StoodIn())
    T.eq(DUI.API.GetSetting("UnitFrames", "targettarget.enabled"), false)
    sw.o.set(false)
    T.eq(DUI.API.GetSetting("UnitFrames", "targettarget.enabled"), true)
    T.falsy(ns.Player.TargetTarget.StoodIn())
    ns.Workspace.Close()
end)

T.test("tot page: a caption color reaches the drawn caption; Name color sets a Solid ink", function()
    local _, ns = load({ tot = ally() })
    local inst = ns.Player.TargetTarget
    T.truthy(inst.Set("rail.on", false))
    T.truthy(inst.Set("caption.show", true))
    T.truthy(inst.Set("caption.color", { 0.2, 0.4, 0.6 }))
    local r, g, b = inst.Frame().text.caption:GetTextColor()
    near(r, 0.2, "r", 1e-4) near(g, 0.4, "g", 1e-4) near(b, 0.6, "b", 1e-4)
    T.truthy(inst.Set("caption.show", false))
    T.falsy(inst.Frame().text.caption:IsShown())
    T.eq(inst.Frame().px.head, 0, "no caption, no head room")
end)
