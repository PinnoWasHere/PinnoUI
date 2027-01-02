local stub = require("stub")
require("former_look").Use()

-- PenUltimate UI's buff bars (PenUltimateUI/Buffs/Buffs.lua, Study 041-A B; docs/tasks/p2-buffs.yaml) on Daylight
-- UI's real Buffs module and unit frames: the switch, the paint on the bars' buttons only, the
-- edge claim, restrictions and the restore. The aura kind is shared, so every unit-frame and
-- group aura icon (the target's, focus's, pet's, party's and raid's rows) is checked untouched.

local function load()
    local DUI, ns = stub.LoadPlugin({ module = true, buffs = true, before = function()
        _G.GameTooltip = CreateFrame("GameTooltip", "GameTooltip", UIParent)
        CreateFrame("Frame", "BuffFrame", UIParent)
        CreateFrame("Frame", "DebuffFrame", UIParent)
        stub.SetUnits({ player = { name = "Me", class = "PRIEST" }, target = { name = "Mob" },
            focus = { name = "Fo" }, pet = { name = "Pe" } })
    end })
    stub.SetScreen(2560, 1440, 0.64)
    stub.RunTimers()

    -- Daylight UI's own Player, Focus and Pet aura rows (off by default), so their icons exist.

    for _, unit in ipairs({ "player", "focus", "pet" }) do
        DUI:Set("UnitFrames", unit .. "Auras.buffs", true)
        DUI:Set("UnitFrames", unit .. "Auras.debuffs", true)
    end
    stub.RunTimers()
    return DUI, ns
end

-- The named frames an icon sits in, innermost first.
local function owners(b)
    local names, f = {}, b
    for _ = 1, 8 do
        f = f:GetParent()
        if not f then break end
        local n = f:GetName()
        if n then names[#names + 1] = n end
    end
    return table.concat(names, "<")
end

local function set(ns, key, v)
    ns.mod.db.buffs[key] = v
    ns.Buffs.Apply()
    stub.RunTimers()
end

-- Every aura icon by what its info says: the bars' buttons, and the rest (unit frames, tiles).
local function auraFrames(DUI)
    local bars, others = {}, {}
    local h = DUI.API.For("PenUltimateUIProbe").Paint("aura", function(b, parts, info)
        if type(info) == "table" and (info.bar == "buffs" or info.bar == "debuffs") then
            bars[b] = { parts = parts, info = info }
        else
            others[b] = { parts = parts, info = info }
        end
    end)
    stub.RunTimers()
    DUI.API.Off(h)
    stub.RunTimers()
    return bars, others
end

local function count(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

local function vc(t) return { t:GetVertexColor() } end

-- Everything drawn on a button: each region's shown state, alpha, colors and font, each child
-- cooldown's sweep, the number of regions. skip: a region left out (PenUltimate UI's hidden drop);
-- skipFrame: a child frame left out (PenUltimate UI's hidden text layer).
local function snap(f, skip, skipFrame)
    local out = {}
    local function region(r, path)
        if r == skip then return end
        local e = { r:GetObjectType(), r:IsShown(), r:GetAlpha() }
        if r.GetVertexColor and r:GetObjectType() == "Texture" then e[#e + 1] = vc(r) end
        if r.GetFont then
            local file, size, flags = r:GetFont()
            e[#e + 1] = { tostring(file), size, flags }
            e[#e + 1] = { r:GetTextColor() }
        end
        out[path] = e
    end
    local function walk(frame, path)
        for i, r in ipairs({ frame:GetRegions() }) do region(r, path .. "/r" .. i) end
        for i, c in ipairs({ frame:GetChildren() }) do
            if c ~= skipFrame then
                local p = path .. "/c" .. i
                if c:GetObjectType() == "Cooldown" then out[p] = { c:GetDrawSwipe(), c:GetReverse() } end
                walk(c, p)
            end
        end
    end
    walk(f, "")
    return out
end

-- A button's text layer (PenUltimate UI's Buffs.Layer), or nil.
local function layerOf(ns, b) return ns.Buffs.Layer and ns.Buffs.Layer(b) end

local function snapAll(list, ns)
    local out = {}
    for b in pairs(list) do
        local L = ns and layerOf(ns, b)
        out[b] = snap(b, ns and ns.Render.AuraDropOf(b) or nil, L and L.over or nil)
    end
    return out
end

local function noErrors()
    T.eq(stub.lockErrors, 0, "no call on a locked aura button")
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end

local function firstOf(list, bar, helpful)
    for b, r in pairs(list) do
        if r.info.bar == bar and (helpful == nil or r.info.helpful == helpful) and not r.info.weapon then return b, r.parts end
    end
end

T.test("buffs: ships off; off paints nothing and claims nothing", function()
    local DUI, ns = load()
    T.eq(ns.DEFAULTS.buffs.enabled, false)
    local bars = auraFrames(DUI)
    T.truthy(count(bars) > 0, "fixture: the bars have buttons")
    ns.Buffs.Apply()
    stub.RunTimers()
    T.eq(ns.Buffs.State(), "off")
    T.falsy(DUI.APIReport.Painting("aura"), "no aura painter")
    T.falsy(DUI.APIReport.Owned("aura", "edge"))
    for b in pairs(bars) do T.isnil(ns.Render.AuraDropOf(b), "no drop made") end
    noErrors()
end)

T.test("buffs: on dresses every buff and debuff bar button as 041-A B, claiming nothing", function()
    local DUI, ns = load()
    local bars = auraFrames(DUI)
    local buff, bp = firstOf(bars, "buffs", true)
    local debuff, dp = firstOf(bars, "debuffs")
    T.truthy(buff and debuff, "fixture: a buff and a debuff button")
    local edgeBuff, edgeDebuff = vc(bp.edge), vc(dp.edge)
    set(ns, "enabled", true)
    T.eq(ns.Buffs.State(), "on")
    T.falsy(DUI.APIReport.Owned("aura", "edge"), "Category claims nothing")
    T.eq(count(ns.Buffs.Painted()), count(bars), "every bar button painted")
    local S = ns.Style.BUFFS
    for b, r in pairs(bars) do
        local d = ns.Render.AuraDropOf(b)
        T.truthy(d and d:IsShown(), "drop shown")
        local c = vc(d)
        T.near(c[1], S.shadow[1], 1e-6); T.near(c[4], S.shadowAlpha, 1e-6)
        if r.parts.cooldown then
            T.eq(r.parts.cooldown:GetDrawSwipe(), true, "the sweep on")
        end
        T.eq(r.parts.shade:GetAlpha(), 0, "no inner shade")
        local tc = { r.parts.count:GetTextColor() }
        T.near(tc[1], S.stacks[1], 1e-6)
    end
    T.deq(vc(bp.edge), edgeBuff, "a buff's edge keeps Daylight UI's category color")
    T.deq(vc(dp.edge), edgeDebuff, "a debuff's edge keeps its dispel color")
    noErrors()
end)

T.test("buffs: Custom edge colors buffs only, claiming nothing; Category gives it back", function()
    local DUI, ns = load()
    local bars = auraFrames(DUI)
    local _, bp = firstOf(bars, "buffs", true)
    local _, dp = firstOf(bars, "debuffs")
    local edgeBuff, edgeDebuff = vc(bp.edge), vc(dp.edge)
    set(ns, "enabled", true)
    ns.mod.db.buffs.edgeColor = { 0.1, 0.9, 0.2 }
    ns.mod.db.buffs.edgeAlpha = 0.5
    set(ns, "edgeSource", "custom")
    T.falsy(DUI.APIReport.Owned("aura", "edge"), "nothing claimed: Daylight UI paints its edge first")
    T.deq(vc(bp.edge), { 0.1, 0.9, 0.2, 0.5 })
    T.deq(vc(bp.edgeR), { 0.1, 0.9, 0.2, 0.5 })
    T.deq(vc(dp.edge), edgeDebuff, "a debuff's edge stays the client's")
    DUI:Set("Buffs", "settings.iconSize", 26)
    stub.RunTimers()
    T.deq(vc(bp.edge), { 0.1, 0.9, 0.2, 0.5 }, "kept through Daylight UI's restyle")
    set(ns, "edgeSource", "category")
    T.deq(vc(bp.edge), edgeBuff, "Daylight UI's category color back")
    noErrors()
end)

T.test("buffs: unit-frame and group aura icons stay untouched through on, Custom, settings and off", function()
    local DUI, ns = load()
    local _, others = auraFrames(DUI)
    local kinds = {}
    for _, r in pairs(others) do kinds[tostring(r.info and r.info.frame)] = true end
    T.truthy(kinds.buff and kinds.debuff, "fixture: unit frame buff and debuff rows")
    T.truthy(kinds.gdebuff and kinds.gcc, "fixture: group tile debuffs and crowd control")
    local rows = {}
    for b in pairs(others) do
        for _, unit in ipairs({ "player", "target", "focus", "pet" }) do
            if owners(b):find("DaylightUIFrame_" .. unit, 1, true) then rows[unit] = true end
        end
    end
    T.deq(rows, { player = true, target = true, focus = true, pet = true }, "fixture: each unit frame's aura row")
    local before = snapAll(others)
    set(ns, "enabled", true)
    T.deq(snapAll(others), before, "on")
    for b in pairs(others) do T.isnil(ns.Buffs.Painted()[b], "never painted") end
    set(ns, "edgeSource", "custom")
    T.deq(snapAll(others), before, "Custom edge")
    set(ns, "shadowAlpha", 0.3)
    set(ns, "timeSize", 14)
    DUI:Set("Buffs", "settings.iconSize", 24)
    stub.RunTimers()
    T.deq(snapAll(others), before, "settings and a Daylight UI restyle")
    set(ns, "enabled", false)
    T.deq(snapAll(others), before, "off")
    noErrors()
end)

T.test("buffs: off gives every bar button back exactly as Daylight UI drew it", function()
    local DUI, ns = load()
    local bars = auraFrames(DUI)
    local before = snapAll(bars)
    set(ns, "enabled", true)
    set(ns, "edgeSource", "custom")
    set(ns, "enabled", false)
    T.eq(ns.Buffs.State(), "off")
    T.falsy(DUI.APIReport.Painting("aura"))
    T.deq(snapAll(bars, ns), before)
    for b in pairs(bars) do
        local d = ns.Render.AuraDropOf(b)
        T.truthy(d == nil or not d:IsShown(), "drop hidden")
    end
    ns.mod.db.buffs.enabled = true
    ns.mod.db.enabled = false
    ns.Buffs.Apply()
    stub.RunTimers()
    T.eq(ns.Buffs.State(), "off", "PenUltimate UI off takes it down too")
    noErrors()
end)

T.test("buffs: under a PvP restriction nothing locked is touched; paint and restore run when it lifts", function()
    local DUI, ns = load()
    local bars = auraFrames(DUI)
    local before = snapAll(bars)
    stub.SetRestriction("PvPMatch", true)
    set(ns, "enabled", true)
    T.eq(ns.Buffs.State(), "on")
    for b in pairs(bars) do T.isnil(ns.Render.AuraDropOf(b), "nothing made while locked") end
    noErrors()
    stub.SetRestriction("PvPMatch", false)
    stub.RunTimers()
    local b1 = next(bars)
    T.truthy(ns.Render.AuraDropOf(b1) and ns.Render.AuraDropOf(b1):IsShown(), "painted once it lifted")
    stub.SetRestriction("PvPMatch", true)
    set(ns, "shadowAlpha", 0.2)
    set(ns, "enabled", false)
    T.truthy(ns.Render.AuraDropOf(b1):IsShown(), "the restore waits")
    noErrors()
    stub.SetRestriction("PvPMatch", false)
    stub.RunTimers()
    T.deq(snapAll(bars, ns), before, "restored after it lifted")
    noErrors()
end)

T.test("buffs: a restore queued while locked does nothing once the switch is back on", function()
    local DUI, ns = load()
    local bars = auraFrames(DUI)
    set(ns, "enabled", true)
    stub.SetRestriction("PvPMatch", true)
    set(ns, "enabled", false)
    set(ns, "enabled", true)
    stub.SetRestriction("PvPMatch", false)
    stub.RunTimers()
    for b in pairs(bars) do T.truthy(ns.Render.AuraDropOf(b):IsShown(), "still dressed") end
    noErrors()
end)

T.test("buffs: settings repaint the bars, and Daylight UI's restyles keep PenUltimate UI's look", function()
    local DUI, ns = load()
    local bars = auraFrames(DUI)
    local b, parts = firstOf(bars, "buffs", true)
    set(ns, "enabled", true)
    set(ns, "shadowAlpha", 0.25)
    T.near(vc(ns.Render.AuraDropOf(b))[4], 0.25, 1e-6)
    set(ns, "swipe", false)
    T.eq(parts.cooldown:GetDrawSwipe(), false)
    set(ns, "shadeAlpha", 0.5)
    T.eq(parts.shade:GetAlpha(), 0.5)
    set(ns, "stacksSize", 16)
    local _, size = parts.count:GetFont()
    local want = select(2, parts.count:GetFont())
    DUI:Set("Buffs", "settings.iconSize", 28)
    stub.RunTimers()
    T.eq(select(2, parts.count:GetFont()), want, "the stacks keep PenUltimate UI's size after Daylight UI's restyle")
    T.truthy(size and size > 0)
    T.truthy(ns.Render.AuraDropOf(b):IsShown())
    noErrors()
end)


-- == Fix pass 1 (docs/tasks/p2-buffs.yaml, Codex round 1: B1, B2, B3, C1) ==

local function weapon(i) return DaylightUIBuffsWeapons.buttons[i] end

local function imbues(n)
    local list = {}
    for slot = 0, n - 1 do
        list[#list + 1] = { slot = slot, timeLeft = 1800000, charges = 0, enchantIconID = 135, enchantType = 3 }
    end
    stub.SetWeaponEnchants(list)
    stub.FireEvent("WEAPON_ENCHANT_CHANGED")
end

-- Daylight UI's weapon strip lays out again on its own ticker after a restyle.
local function tick()
    for _ = 1, 30 do stub.RunOnUpdate(DaylightUIBuffsWeapons, 1 / 60) end
    stub.RunTimers()
end

local function edgeOf(b)
    local out = {}
    for _, t in ipairs({ b.Edge, b.EdgeR }) do out[#out + 1] = vc(t) end
    for _, key in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do out[#out + 1] = vc(b.Caps[key]) end
    return out
end

local function edgeIs(b, c, what)
    for i, got in ipairs(edgeOf(b)) do
        for k = 1, 4 do T.near(got[k], c[k], 1e-6, what .. " (piece " .. i .. ")") end
    end
end

T.test("buffs: imbues made in a fight wear the Custom edge at once and once every restriction lifts, native after off", function()
    local _, ns = load()
    local BL = stub.buffs
    for _ = 1, 70 do stub.RunOnUpdate(DaylightUIBuffsWeapons, 1 / 60) end
    local native = { BL.Widgets.CategoryColor("weapon") }
    native[4] = 1
    T.truthy(native[1] ~= 0.65 or native[2] ~= 0.65, "fixture: the weapon category is not the made-up gray")
    local custom = { 0.1, 0.9, 0.2, 1 }
    ns.mod.db.buffs.edgeColor = { 0.1, 0.9, 0.2 }
    set(ns, "enabled", true)
    set(ns, "edgeSource", "custom")
    T.isnil(weapon(1), "fixture: no imbue button yet")

    stub.EnterCombat()
    imbues(1)
    T.truthy(weapon(1) and weapon(1):IsShown(), "the first imbue shows in the fight")
    edgeIs(weapon(1), custom, "first imbue: Custom in the fight")
    stub.SetRestriction("Encounter", true)
    imbues(2)
    T.truthy(weapon(2) and weapon(2):IsShown(), "the second imbue shows in the fight")
    edgeIs(weapon(2), custom, "second imbue: Custom in the fight")
    stub.LeaveCombat()
    stub.RunTimers()
    edgeIs(weapon(2), custom, "the encounter still holds Daylight UI's painters")
    stub.SetRestriction("Encounter", false)
    stub.RunTimers()
    edgeIs(weapon(1), custom, "first imbue: Custom once it lifts")
    edgeIs(weapon(2), custom, "second imbue: Custom once it lifts")
    for _, b in ipairs({ weapon(1), weapon(2) }) do T.isnil(rawget(b.Edge, "__gradient")) end

    -- A gradient weapon category: the Custom color covers it; off gives the gradient back.

    BL.Categories.SetStyle("weapon", "gradient")
    BL.Bar:Restyle()
    tick()
    T.eq(BL.Bar.weaponLayoutDirty, false, "fixture: the strip laid out again")
    edgeIs(weapon(1), custom, "Custom over a gradient category")
    T.isnil(rawget(weapon(1).Edge, "__gradient"), "no gradient left under the Custom color")
    set(ns, "enabled", false)
    T.truthy(rawget(weapon(1).Edge, "__gradient"), "off: Daylight UI's gradient back")
    BL.Categories.SetStyle("weapon", "solid")
    BL.Bar:Restyle()
    tick()
    edgeIs(weapon(1), native, "off: Daylight UI's own edge")
    edgeIs(weapon(2), native, "off: Daylight UI's own edge")
    noErrors()
end)

T.test("buffs: Custom edge to Category gives Daylight UI's edge back at once on imbues", function()
    local _, ns = load()
    for _ = 1, 70 do stub.RunOnUpdate(DaylightUIBuffsWeapons, 1 / 60) end
    imbues(1)
    local native = edgeOf(weapon(1))
    set(ns, "enabled", true)
    ns.mod.db.buffs.edgeColor = { 0.1, 0.9, 0.2 }
    set(ns, "edgeSource", "custom")
    edgeIs(weapon(1), { 0.1, 0.9, 0.2, 1 }, "Custom")
    set(ns, "edgeSource", "category")
    T.deq(edgeOf(weapon(1)), native, "Category: Daylight UI's edge")
    noErrors()
end)

-- The texts a sweep could cover on a bar button: the timer, the stacks and the badge.
local function texts(parts) return { parts.duration, parts.count, parts.badge } end

-- The client refuses addon code a new parent for anything inside its aura buttons (seen in game,
-- 2026-12-17), so the timer, stacks and badge stay on the button Daylight UI made them on, and the
-- paint runs to its end at every timer place.
T.test("buffs: the timer, stacks and badge stay on their button at every timer place, and the paint completes", function()
    local DUI, ns = load()
    local bars = auraFrames(DUI)
    set(ns, "enabled", true)
    set(ns, "swipeAlpha", 1)
    local n = 0
    for _, pos in ipairs({ "top", "middle", "bottom" }) do
        DUI:Set("Buffs", "settings.timePos", pos)
        stub.RunTimers()
        for b, r in pairs(bars) do
            local clock = r.parts.cooldown
            if clock then
                T.eq(clock:GetDrawSwipe(), true, "the sweep on")
                for _, fs in ipairs(texts(r.parts)) do
                    T.eq(fs:GetParent(), b, pos .. ": on the button")
                    local _, rel = fs:GetPoint(1)
                    T.eq(rel, b, pos .. ": still placed on the button by Daylight UI")
                    n = n + 1
                end
                if r.parts.shade then T.eq(r.parts.shade:GetAlpha(), 0, pos .. ": the paint ran past the sweep") end
            end
        end
    end
    T.truthy(n > 0, "fixture: bar buttons with a cooldown")
    T.eq(stub.parentRefusals, 0, "no refused parent")
    set(ns, "enabled", false)
    for b, r in pairs(bars) do
        for _, fs in ipairs(texts(r.parts)) do T.eq(fs:GetParent(), b, "off: on the button") end
    end
    noErrors()
end)

-- The sweep is a child frame and draws over every region of its button. The bars' buttons get a
-- text layer over it whose timer and stacks the client writes into (owner, 2026-12-17: "push the
-- sweep layer down below the text").

local function points(fs)
    local out = {}
    for i = 1, fs:GetNumPoints() do
        local p, rel, rp, x, y = fs:GetPoint(i)
        out[i] = { p, tostring(rel), rp, x, y }
    end
    return out
end

-- The bar buttons with a sweep: button -> parts.
local function swept(bars)
    local out = {}
    for b, r in pairs(bars) do
        if r.parts.cooldown then out[b] = r.parts end
    end
    return out
end

T.test("buffs: the timer and stacks draw over the sweep at 100% at every timer place", function()
    local DUI, ns = load()
    local bars = auraFrames(DUI)
    local list = swept(bars)
    T.truthy(count(list) > 0, "fixture: bar buttons with a sweep")
    local native = {}
    for b in pairs(list) do native[b] = b.__timeOpts end
    set(ns, "enabled", true)
    set(ns, "swipeAlpha", 1)
    for _, pos in ipairs({ "top", "middle", "bottom" }) do
        DUI:Set("Buffs", "settings.timePos", pos)
        stub.RunTimers()
        for b, parts in pairs(list) do
            local L = layerOf(ns, b)
            T.truthy(L, pos .. ": a text layer")
            local cd = parts.cooldown
            T.eq(cd:GetDrawSwipe(), true, "the sweep on")
            T.eq(ns.Get("buffs.swipeAlpha"), 1, "at 100%")
            T.truthy(stub.DrawnOver(L.time:GetParent(), cd), pos .. ": the timer over the sweep")
            T.truthy(stub.DrawnOver(L.count:GetParent(), cd), pos .. ": the stacks over the sweep")
            T.eq(b.__time, L.time, pos .. ": the client writes the layer's timer")
            T.eq(b.__count, L.count, pos .. ": the client writes the layer's stacks")
            T.deq(points(L.time), points(parts.duration), pos .. ": the timer where Daylight UI places its own")
            T.deq(points(L.count), points(parts.count), pos .. ": the stacks where Daylight UI places its own")
            T.eq(L.time:IsShown(), parts.duration:IsShown(), pos .. ": the timer shown as Daylight UI's")
            T.deq({ L.time:GetFont() }, { parts.duration:GetFont() }, pos .. ": the timer in PenUltimate UI's font")
            local ours, own = { L.count:GetTextColor() }, { parts.count:GetTextColor() }
            T.deq({ ours[1], ours[2], ours[3] }, { own[1], own[2], own[3] }, pos .. ": the stacks' color")
            T.eq(parts.duration:GetAlpha(), 0, pos .. ": Daylight UI's timer hidden")
            T.eq(parts.count:GetAlpha(), 0, pos .. ": Daylight UI's stacks hidden")

            -- Daylight UI's formatter and warm curve (none on debuffs) ride along.

            local o, was = b.__timeOpts, native[b]
            T.eq(type(o), type(was), pos .. ": the timer's options as Daylight UI gives them")
            if type(was) == "table" then
                T.eq(o.textFormatter ~= nil, was.textFormatter ~= nil, pos .. ": the formatter")
                T.eq(o.textColor ~= nil, was.textColor ~= nil, pos .. ": the warm curve")
                if was.textColor then T.eq(o.textColor.property, was.textColor.property) end
            end
        end
    end
    T.eq(stub.parentRefusals, 0, "no refused parent")
    T.eq(ns.Buffs.Refused and ns.Buffs.Refused(), 0, "nothing refused")
    noErrors()
end)

-- The client keeps one opacity per text: the later of SetAlpha's and SetTextColor's (stub.AlphaRule).
T.test("buffs: the timer and stacks are seen once, over the sweep, and off shows Daylight UI's again", function()
    stub.AlphaRule = true
    local ok, why = pcall(function()
        local DUI, ns = load()
        local list = swept(auraFrames(DUI))
        T.truthy(count(list) > 0, "fixture: bar buttons with a sweep")
        set(ns, "enabled", true)
        for _, alpha in ipairs({ 1, 0.5 }) do
            set(ns, "stacksAlpha", alpha)
            for b, parts in pairs(list) do
                T.near(layerOf(ns, b).count:GetAlpha(), alpha, 1e-6, "the layer's stacks at their own opacity")
                T.eq(parts.count:GetAlpha(), 0, "Daylight UI's stacks unseen")
                T.eq(parts.duration:GetAlpha(), 0, "Daylight UI's timer unseen")
            end
        end
        set(ns, "enabled", false)
        for _, parts in pairs(list) do
            T.eq(parts.count:GetAlpha(), 1, "off: its stacks show")
            T.eq(parts.duration:GetAlpha(), 1, "off: its timer shows")
        end
        noErrors()
    end)
    stub.AlphaRule = nil
    if not ok then error(why, 0) end
end)

T.test("buffs: off gives the client Daylight UI's texts back, and the sweep's level never moves", function()
    local DUI, ns = load()
    local bars = auraFrames(DUI)
    local list = swept(bars)
    local level = {}
    for b, parts in pairs(list) do
        T.eq(b.__time, parts.duration, "fixture: Daylight UI's timer bound")
        T.eq(b.__count, parts.count, "fixture: Daylight UI's stacks bound")
        level[b] = parts.cooldown:GetFrameLevel()
    end
    set(ns, "enabled", true)
    set(ns, "swipeAlpha", 1)
    for b, parts in pairs(list) do
        local L = layerOf(ns, b)
        T.truthy(L, "on: a text layer")
        T.eq(b.__count, L.count, "on: the layer's stacks")
        T.eq(parts.cooldown:GetFrameLevel(), level[b], "on: the sweep's level")
    end
    set(ns, "enabled", false)
    for b, parts in pairs(list) do
        local L = layerOf(ns, b)
        T.eq(b.__time, parts.duration, "off: Daylight UI's timer bound")
        T.eq(b.__count, parts.count, "off: Daylight UI's stacks bound")
        T.eq(parts.duration:GetAlpha(), 1, "off: Daylight UI's timer shown")
        T.eq(parts.count:GetAlpha(), 1, "off: Daylight UI's stacks shown")
        T.falsy(L.over:IsShown(), "off: the layer hidden")
        T.eq(parts.cooldown:GetFrameLevel(), level[b], "off: the sweep's level")
    end

    -- On again: the same layer taken again.

    set(ns, "enabled", true)
    for b in pairs(list) do
        local L = layerOf(ns, b)
        T.truthy(L.over:IsShown(), "on again: the layer shown")
        T.eq(b.__count, L.count, "on again: the layer's stacks")
        T.eq(b.__time, L.time, "on again: the layer's timer")
    end
    noErrors()
end)

T.test("buffs: a button that refuses the text layer keeps its texts under the sweep, and the paint completes", function()
    local DUI, ns = load()
    local bars = auraFrames(DUI)
    local list = swept(bars)
    local refused, rp = next(list)
    local tries = 0
    rawset(refused, "SetApplicationCount", function(self, fs)
        if fs ~= rp.count then
            tries = tries + 1
            error("FontString:SetParent(): Function call not permitted due to forbidden aspect 'ChangeParent'")
        end
        self.__count = fs
    end)
    set(ns, "enabled", true)
    set(ns, "swipeAlpha", 1)
    T.eq(layerOf(ns, refused), false, "the refusing button has no layer")
    T.eq(refused.__time, rp.duration, "its timer back with the client")
    T.eq(refused.__count, rp.count, "its stacks still with the client")
    T.eq(rp.duration:GetAlpha(), 1, "its timer shown")
    T.eq(rp.count:GetAlpha(), 1, "its stacks shown")
    T.truthy(rp.cooldown:GetDrawSwipe(), "its sweep on")
    if rp.shade then T.eq(rp.shade:GetAlpha(), 0, "the paint ran to its end") end
    T.near(select(2, rp.duration:GetFont()), ns.Get("buffs.timeSize"), 1e-3, "its timer in PenUltimate UI's size")
    T.eq(ns.Buffs.Refused(), 1, "one button refused")
    local lifted = 0
    for b in pairs(list) do
        if b ~= refused then
            T.truthy(layerOf(ns, b), "every other button lifted")
            lifted = lifted + 1
        end
    end
    T.truthy(lifted > 0, "fixture: other buttons with a sweep")

    -- Not asked again this session.

    ns.Buffs.Repaint()
    stub.RunTimers()
    T.eq(tries, 1, "one try")
    set(ns, "enabled", false)
    T.eq(refused.__count, rp.count, "off: its stacks with the client")

    -- The refusal is reported once, through Daylight UI's guard.

    T.eq(stub.lockErrors, 0, "no call on a locked aura button")
    T.eq(#stub.errors, 1, "one report")
    T.truthy(tostring(stub.errors[1]):find("ChangeParent", 1, true), "the client's refusal reported")
end)

local REF = 1.2 -- physical px per logical unit at 1440p and 0.64

local function sizes(parts)
    return select(2, parts.duration:GetFont()), select(2, parts.count:GetFont())
end

local function control(ns, page, label)
    ns.Workspace.Open(page)
    local win = ns.Workspace.Window()
    for _, row in ipairs(win.page.rows) do
        for _, k in ipairs(row.controls or {}) do
            if k and k.label and T.label(k) == label then return k end
        end
    end
end

T.test("buffs: text sizes are logical, so they keep their share of the button at every UI scale", function()
    local DUI, ns = load()
    local bars = auraFrames(DUI)
    local _, parts = firstOf(bars, "buffs", true)
    set(ns, "enabled", true)
    T.near(ns.Get("buffs.timeSize"), 11 / REF, 1e-9, "the 11 px reference timer, stored logical")
    T.near(ns.Get("buffs.stacksSize"), 12 / REF, 1e-9, "the 12 px reference stacks, stored logical")
    for _, scale in ipairs({ 0.64, 0.5333, 0.75 }) do
        stub.SetScreen(2560, 1440, scale)
        ns.Buffs.Repaint()
        stub.RunTimers()
        local t, c = sizes(parts)
        T.near(t, 11 / REF, 1e-3, scale .. ": timer in the button's units")
        T.near(c, 12 / REF, 1e-3, scale .. ": stacks in the button's units")
        T.near(ns.Get("buffs.timeSize"), 11 / REF, 1e-9, scale .. ": the saved value unchanged")
    end
    stub.SetScreen(2560, 1440, 0.64)

    -- A player's own size from the page, and its reset.

    local c = control(ns, "buffs", "Timer size")
    T.truthy(c, "the page has Timer size")
    c.o.set(12)
    stub.RunTimers()
    T.eq(ns.Get("buffs.timeSize"), 12)
    stub.SetScreen(2560, 1440, 0.5333)
    ns.Buffs.Repaint()
    stub.RunTimers()
    T.near((sizes(parts)), 12, 1e-3, "the player's size, logical at 0.5333")
    c.o.reset.run()
    stub.RunTimers()
    T.near(ns.Get("buffs.timeSize"), 11 / REF, 1e-9, "reset: the reference default")
    T.near((sizes(parts)), 11 / REF, 1e-3, "reset: drawn")
    ns.Workspace.Close()
    noErrors()
end)

T.test("buffs: the General numbers and General fonts reach the bars from the General page, waiting out a restriction", function()
    local DUI, ns = load()
    local M = ns.Media
    local bars = auraFrames(DUI)
    local _, parts = firstOf(bars, "buffs", true)
    local drawn, font = {}, ns.Render.Font
    ns.Render.Font = function(fs, key, ...)
        drawn[fs] = M.FontFile(key)
        return font(fs, key, ...)
    end
    set(ns, "enabled", true)
    local function file() return drawn[parts.duration] end
    T.eq(file(), M.Fonts.AsapCondensed500, "General numbers: Asap Condensed 500")
    local numbers = control(ns, "general", "Numbers font")
    T.truthy(numbers, "the General page has Numbers font")
    numbers.o.set("AsapCondensed600")
    stub.RunTimers()
    T.eq(file(), M.Fonts.AsapCondensed600, "a General numbers pick reaches the timer")
    numbers.o.reset.run()
    stub.RunTimers()
    T.eq(file(), M.Fonts.AsapCondensed500, "its reset too")

    stub.SetRestriction("PvPMatch", true)
    numbers.o.set("AsapCondensed600")
    stub.RunTimers()
    T.eq(file(), M.Fonts.AsapCondensed500, "locked: it waits")
    noErrors()
    stub.SetRestriction("PvPMatch", false)
    stub.RunTimers()
    T.eq(file(), M.Fonts.AsapCondensed600, "applied once it lifts")

    -- The General font, when the page picks it; a local font ignores both.

    set(ns, "font", M.GENERAL)
    local font = control(ns, "general", "Font")
    font.o.set("Pinline450")
    stub.RunTimers()
    T.eq(file(), M.Fonts.Pinline450, "a General font pick reaches it")
    set(ns, "font", "AsapCondensed600")
    font.o.set("AsapCondensed600")
    numbers.o.set("Pinline450")
    stub.RunTimers()
    T.eq(file(), M.Fonts.AsapCondensed600, "an explicit local font stands")
    ns.Workspace.Close()
    ns.Render.Font = font
    noErrors()
end)

-- A client text's point can come back unusable: nothing, a secret offset or a forbidden region
-- (owner's error, 2026-12-19: "FontString:SetPoint(): Usage"). The layer's text then sits on the
-- client text itself, and SetPoint only ever gets a usable point.

T.test("buffs: an unusable client text point puts the layer's text on the client text", function()
    local DUI, ns = load()
    local list = swept(auraFrames(DUI))
    local b, parts = next(list)
    T.truthy(b, "fixture: a bar button with a sweep")
    set(ns, "enabled", true)
    stub.RunTimers()
    local L = layerOf(ns, b)
    T.truthy(L, "a text layer")

    local forbidden = CreateFrame("Frame", nil, UIParent)
    forbidden.IsForbidden = function() return true end
    local answers = {
        { "nothing", function() return nil end },
        { "secret x", function() return "BOTTOM", b, "BOTTOM", stub.Secret(0), 2 end },
        { "secret y", function() return "BOTTOM", b, "BOTTOM", 0, stub.Secret(2) end },
        { "forbidden region", function() return "BOTTOM", forbidden, "BOTTOM", 0, 2 end },
        { "no relative point", function() return "BOTTOM", b, nil, 0, 2 end },
    }
    for _, case in ipairs(answers) do
        local name, answer = case[1], case[2]
        parts.duration.GetPoint = function() return answer() end
        parts.duration.GetNumPoints = function() return 1 end
        local bad = 0
        local real = L.time.SetPoint
        L.time.SetPoint = function(self, p, rel, rp, x, y, ...)
            if type(p) ~= "string" or type(rp) ~= "string" or rel == forbidden
                or (x ~= nil and issecretvalue(x))
                or (y ~= nil and issecretvalue(y)) then bad = bad + 1 end
            return real(self, p, rel, rp, x, y, ...)
        end
        DUI:Set("Buffs", "settings.timePos", "top")
        DUI:Set("Buffs", "settings.timePos", "bottom")
        stub.RunTimers()
        L.time.SetPoint = real
        T.eq(bad, 0, name .. ": SetPoint got only a usable point")
        local p, rel = L.time:GetPoint(1)
        T.eq(p, "CENTER", name .. ": on the client text's center")
        T.eq(rel, parts.duration, name .. ": on the client text")
    end
    parts.duration.GetPoint, parts.duration.GetNumPoints = nil, nil
    noErrors()
end)

-- The client answers IsShown on a text it writes into with a secret (owner's error, 2026-12-20:
-- "Buffs.lua:156: bad argument #1 to 'SetShown'"). The layer's timer follows Daylight UI's plain
-- "Show time left" setting instead, as Daylight UI's Widgets.Fit shows its own.
-- The pinned fake game's secret guard checks its own frame rather than the caller's, so this
-- test refuses a secret in the layer's SetShown itself.

T.test("buffs: the layer's timer follows Daylight UI's Show time left, never the client text's shown state", function()
    local DUI, ns = load()
    local list = swept(auraFrames(DUI))
    local b, parts = next(list)
    T.truthy(b, "fixture: a bar button with a sweep")
    set(ns, "enabled", true)
    stub.RunTimers()
    local L = layerOf(ns, b)
    T.truthy(L, "a text layer")

    local refusedShown = 0
    local real = L.time.SetShown
    L.time.SetShown = function(self, v)
        if issecretvalue(v) then
            refusedShown = refusedShown + 1
            error("bad argument #1 to 'SetShown' (Secret values are only allowed during untainted execution for this argument.)", 2)
        end
        return real(self, v)
    end
    parts.duration.IsShown = function() return stub.Secret(true) end
    parts.duration.IsVisible = function() return stub.Secret(true) end

    for _, show in ipairs({ false, true }) do
        DUI:Set("Buffs", "settings.showTimers", show)
        stub.RunTimers()
        T.eq(layerOf(ns, b), L, tostring(show) .. ": the same text layer")
        T.eq(L.time:IsShown(), show, tostring(show) .. ": the timer shown as Daylight UI's setting says")
        T.eq(b.__time, L.time, tostring(show) .. ": the client writes the layer's timer")
    end
    T.eq(refusedShown, 0, "no secret shown state passed on")
    T.eq(ns.Buffs.Refused(), 0, "nothing refused")
    L.time.SetShown, parts.duration.IsShown, parts.duration.IsVisible = nil, nil, nil
    noErrors()
end)

T.test("buffs: Settings hooks the buff categories the first time it opens, never again", function()
    local _, ns = load()
    local hook, n = ns.me.Hook, 0
    ns.me.Hook = function(t, name, f)
        if name == "Fire" or name == "Changed" then n = n + 1 end
        return hook(t, name, f)
    end
    ns.Workspace.Open()
    T.eq(n, 2, "the categories and the aura lists")
    ns.Workspace.Close()
    for _ = 1, 4 do stub.RunTimers() end
    n = 0
    ns.Workspace.Open()
    T.eq(n, 0, "opened again")
    ns.Workspace.Close()
end)
