local stub = require("stub")

-- The swing timer's weapon icon on a hand on its own in the joined housing (D15; task
-- docs/tasks/swing-icon.yaml). Off at first use. On, it always shows, whatever the housing's
-- width, at its own anchor, size and offsets. Its default sits just outside the housing on the
-- frame's leading side, mirrored with the frame. The housing never gives up room to it.

-- PenUltimate UI at 5120 x 1440 and UI scale 0.64: 1.2 px a unit, 1 px a reference px.
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = { name = "Pinno", class = "WARRIOR", isPlayer = true, health = 620,
            maxHealth = 1000, pct = 62, power = 50, maxPower = 100, powerType = 1, powerToken = "RAGE",
            guid = "Player-1-0000TEST", level = 60 } })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    if o.mirror then ns.Player.SELF.mirror = true end
    if o.saved then
        ns.mod.db.instances = ns.mod.db.instances or {}
        ns.mod.db.instances.player = o.saved
    end
    for k, v in pairs(o.set or {}) do ns.Player.Set(k, v) end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    return DUI, ns
end

local function swing(ns) return ns.Player.Production.swing end
local function lane(ns, key) return swing(ns).lanes[key] end
local function house(ns, key) return swing(ns).houses[key] end
local function swing_(t, dur) stub.FireEvent("PLAYER_SWING", dur, Enum.PlayerSwingType[t]) end

-- A frame's box in px of its parent: left, top (down), width, height.
local function box(ns, f)
    local _, _, _, x, y = f:GetPoint(1)
    local px = ns.Geometry.Px(f, 1)
    local function r(v) return math.floor(v / px + 0.5) end
    return { l = r(x), t = r(-y), w = r(f:GetWidth()), h = r(f:GetHeight()) }
end

local function overlaps(a, b)
    return a.l < b.l + b.w and b.l < a.l + a.w and a.t < b.t + b.h and b.t < a.t + a.h
end

-- The housing's box with its stroke.
local function housing(ns, key)
    local o = house(ns, key)
    local b = box(ns, o.frame)
    return { l = b.l - o.pad, t = b.t - o.pad, w = b.w + 2 * o.pad, h = b.h + 2 * o.pad }, o
end

local ON = { ["swingMain.detach"] = true, ["swingMain.showIcon"] = true }

local function with(t)
    local out = {}
    for k, v in pairs(ON) do out[k] = v end
    for k, v in pairs(t or {}) do out[k] = v end
    return out
end

local function snapshot(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = snapshot(v) end
    return out
end

T.test("swing icon: off at first use for every hand", function()
    local _, ns = load({ set = { ["swingMain.detach"] = true } })
    local s = ns.Player.Settings()
    for _, p in ipairs({ "swingMain", "swingOff", "swingRanged" }) do
        T.eq(s[p .. ".showIcon"], false, p .. " off")
        T.isnil(rawget(ns.Layout.Peek("player"), p .. ".showIcon"), p .. " not written")
    end
    T.eq(s["swing.showIcon"], false, "the group's weapon icons off")
    swing_("MainHand", 2.6)
    T.falsy(lane(ns, "main").b.icon:IsShown(), "no icon drawn")
end)

T.test("swing icon: a narrow, thick housing keeps its icon", function()
    local _, ns = load({ set = with({ ["swingMain.width"] = 40, ["swingMain.thickness"] = 40 }) })
    swing_("MainHand", 2.6)
    T.truthy(lane(ns, "main").b.icon:IsShown(), "the icon shows whatever the housing's width")
end)

T.test("swing icon: the housing keeps its full width with the icon on", function()
    local _, ns = load({ set = { ["swingMain.detach"] = true } })
    swing_("MainHand", 2.6)
    local without = housing(ns, "pod:main")
    local thick = ns.Player.Settings()["swingMain.thickness"]
    ns.Player.Set("swingMain.showIcon", true)
    local with_ = housing(ns, "pod:main")
    T.eq(with_.w, without.w, "the same width")
    T.eq(with_.l, without.l, "the same place")
    T.eq(ns.Player.Settings()["swingMain.thickness"], thick, "the set sizes untouched")
end)

T.test("swing icon: the default sits just outside the housing, before it, clear of it", function()
    local _, ns = load({ set = ON })
    swing_("MainHand", 2.6)
    local hb, o = housing(ns, "pod:main")
    local ib = box(ns, lane(ns, "main").b.icon)
    T.falsy(overlaps(ib, hb), "clear of the housing")
    T.eq(ib.l + ib.w + o.e, hb.l, "just before the housing's left")
    T.eq(ib.t + math.floor(ib.w / 2 + 0.5) >= hb.t and ib.t < hb.t + hb.h, true, "level with it")
    T.eq(ib.h, ib.w, "square")
end)

T.test("swing icon: the default follows a mirrored frame to the housing's right", function()
    local _, ns = load({ set = ON, mirror = true })
    T.truthy(ns.Player.SELF.mirror)
    swing_("MainHand", 2.6)
    local hb, o = housing(ns, "pod:main")
    local ib = box(ns, lane(ns, "main").b.icon)
    T.falsy(overlaps(ib, hb), "clear of the housing")
    T.eq(ib.l, hb.l + hb.w + o.e, "just after the housing's right")
end)

for _, case in ipairs({ { "end", false }, { "above", false }, { "below", false }, { "end", true }, { "above", true } }) do
    T.test(("swing icon: anchor %s%s is clear of the housing"):format(case[1], case[2] and ", mirrored" or ""), function()
        local _, ns = load({ set = with({ ["swingMain.iconAnchor"] = case[1] }), mirror = case[2] })
        swing_("MainHand", 2.6)
        local hb = housing(ns, "pod:main")
        local ib = box(ns, lane(ns, "main").b.icon)
        T.falsy(overlaps(ib, hb), "clear of the housing")
        if case[1] == "end" then T.truthy(case[2] and ib.l + ib.w <= hb.l or (not case[2] and ib.l >= hb.l + hb.w)) end
        if case[1] == "above" then T.truthy(ib.t + ib.h <= hb.t) end
        if case[1] == "below" then T.truthy(ib.t >= hb.t + hb.h) end
    end)
end

T.test("swing icon: size and offsets draw as set, overlap and all", function()
    local _, ns = load({ set = ON })
    swing_("MainHand", 2.6)
    local l = lane(ns, "main")
    local was = box(ns, l.b.icon)
    local P = ns.Player
    T.truthy(P.Set("swingMain.iconSize", 40))
    local big = box(ns, l.b.icon)
    T.eq(big.w, 48, "40 units at 1.2 px a unit")
    T.eq(big.h, 48)
    T.truthy(P.Set("swingMain.iconX", 30))
    T.truthy(P.Set("swingMain.iconY", 10))
    local moved = box(ns, l.b.icon)
    T.eq(moved.l - big.l, 36, "X right by 30 units")
    T.eq(big.t - moved.t, 12, "Y up by 10 units")
    local hb = housing(ns, "pod:main")
    T.truthy(overlaps(moved, hb), "a set offset into the housing overlaps it")
    T.truthy(l.b.icon:IsShown())
    T.truthy(was.w < big.w)
end)

T.test("swing icon: its controls are live with the icon on, each with a reset", function()
    local _, ns = load({ set = { ["swingMain.detach"] = true } })
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(6)
    win = ns.Workspace.Window()
    local c = {}
    for _, row in ipairs(win.page.rows) do
        for _, ctl in ipairs(row.controls or {}) do
            local label = type(ctl) == "table" and ((ctl.label and T.label(ctl)) or (ctl.text and ctl.text:GetText())) or nil
            if label then c[label] = c[label] or ctl end
        end
    end
    local labels = { "Icon anchor", "Icon size", "Icon X offset", "Icon Y offset" }
    for _, label in ipairs(labels) do
        T.truthy(c[label], label)
        T.truthy(c[label].o.disabled(), label .. " off while the icon is off")
        T.truthy(c[label].o.reset, label .. " has a reset")
    end
    ns.Player.Set("swingMain.showIcon", true)
    for _, label in ipairs(labels) do T.falsy(c[label].o.disabled(), label .. " live") end
    ns.Player.Set("swingMain.iconSize", 30)
    T.falsy(c["Icon size"].o.reset.isDefault())
    c["Icon size"].o.reset.run()
    T.isnil(rawget(ns.Layout.Peek("player"), "swingMain.iconSize"), "reset clears it")
    ns.Workspace.Close()
end)

T.test("swing icon: a saved on and its place survive a reload", function()
    local _, ns = load({ set = with({ ["swingMain.iconAnchor"] = "below", ["swingMain.iconSize"] = 20,
        ["swingMain.iconX"] = 4, ["swingMain.iconY"] = -2 }) })
    swing_("MainHand", 2.6)
    local before = box(ns, lane(ns, "main").b.icon)
    local saved = snapshot(ns.Layout.Peek("player"))
    local _, ns2 = load({ saved = saved })
    local s = ns2.Player.Settings()
    T.eq(s["swingMain.showIcon"], true, "the saved on kept")
    T.eq(s["swingMain.iconAnchor"], "below")
    T.eq(s["swingMain.iconSize"], 20)
    swing_("MainHand", 2.6)
    T.truthy(lane(ns2, "main").b.icon:IsShown())
    T.deq(box(ns2, lane(ns2, "main").b.icon), before, "drawn where it was")
end)
