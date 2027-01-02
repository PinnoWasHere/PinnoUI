local stub = require("stub")
local H = require("pu_harness")
local BW = require("bagworld")
local TW = require("tooltip_world")

-- The bags open with 200 slots, 150 filled, Daylight UI's tooltips drawn, and a pointer that crosses the
-- slots as the client moves it: the slot left loses the tooltip and its enter hook's hover, the next one
-- fills and shows it (docs/tasks/bags-hover-lag.yaml).

local HW = {}

HW.FRAME = 1 / 60
HW.EASED = 12       -- frames, more than an ease's 0.12 s

local function item(q, id)
    return { iconFileID = id, stackCount = 1, quality = q, hyperlink = "|Hitem:" .. id .. "|h[Item " .. id .. "]|h", itemID = id }
end

local function quiet() stub.RunTimers() end

-- parts: { bags = true, tooltips = true }, PenUltimate UI's modules on. view: "grid", "categories" (Shelf), "list".
function HW.load(view, parts)
    local DUI, ns = stub.LoadPlugin({ module = true, bags = true, tooltip = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        BW.world()()
        TW.world()
    end })
    quiet()
    DUI:Set("Bags", "view", view)
    quiet()
    for bag = 0, 4 do
        BW.state.sizes[bag], BW.state.items[bag] = 40, {}
        for s = 1, 30 do BW.state.items[bag][s] = item(s % 5, bag * 100 + s) end
    end
    local function set(key, v) T.truthy(ns.Daylight.SetOwn(key, v), "the write of " .. key) quiet() end
    if parts.bags or parts.tooltips then set("windows.enabled", true) end
    if (parts.bags or parts.tooltips) and not parts.bags then set("windows.bagsOn", false) end
    if parts.tooltips then set("tooltips.enabled", true) end
    BW.OpenBags()
    stub.bags.Window.Changed(DaylightUIBag)
    quiet()
    for _ = 1, 40 do HW.frame() end
    local slots = {}
    for _, s in ipairs(DaylightUIBag.set.Slots()) do
        local info = C_Container.GetContainerItemInfo(s.bag, s.button:GetID())
        if info then slots[#slots + 1] = { button = s.button, info = info } end
    end
    T.truthy(#slots >= 150, "fixture: 150 filled slots, " .. #slots)
    HW.slots, HW.ns = slots, ns
    return ns, slots
end

function HW.frame(dt)
    dt = dt or HW.FRAME
    stub.RunTimers()
    DaylightUI.Win.Followers.Tick()
    local d = DaylightUI.Win.Feel.Driver()
    if d then stub.RunOnUpdate(d, dt) end
    local m = DaylightUI.Motion.Driver()
    if m then stub.RunOnUpdate(m, dt) end
    if GameTooltip:IsShown() then TW.update() end
end

-- The game's own enter fills the tooltip, then Daylight UI's hook on it runs.
function HW.enter(slot, bare)
    if not bare then
        local id = slot.info.itemID
        GameTooltip.__link = slot.info.hyperlink
        TW.fill(Enum.TooltipDataType.Item, { "Item " .. id, "Soulbound", { "Chest", "Cloth" }, "50 Armor", "+5 Stamina",
            "+7 Intellect", "Durability 40 / 40", "Requires Level 40" })
    end
    slot.button:GetScript("OnEnter")(slot.button)
end

function HW.leave(slot, bare)
    if not bare then GameTooltip:Hide() end
    slot.button:GetScript("OnLeave")(slot.button)
end

-- One slot entered, eased, left and eased back.
function HW.cross(slot, bare)
    HW.enter(slot, bare)
    for _ = 1, HW.EASED do HW.frame() end
    HW.leave(slot, bare)
    for _ = 1, HW.EASED do HW.frame() end
end

-- n slots in frames frames, then every ease to its end.
function HW.sweep(n, frames, bare, first)
    local at
    for f = 1, frames do
        for i = (f - 1) * n / frames + 1, f * n / frames do
            if at then HW.leave(at, bare) end
            at = HW.slots[(first or 0) + i]
            HW.enter(at, bare)
        end
        HW.frame()
    end
    HW.leave(at, bare)
    for _ = 1, HW.EASED do HW.frame() end
end

local function interpreted(f)
    local on = jit and jit.status()
    if jit then
        jit.off()
        jit.flush()
    end
    local ok, e = pcall(f)
    debug.sethook()
    if on then jit.on() end
    if not ok then error(e, 0) end
end

local owner = {}
local function whose(src)
    local w = owner[src]
    if not w then
        w = H.IsPluginFile(src) and "ours" or src:find("DaylightUI", 1, true) and not src:find("DaylightUI/tests/", 1, true)
            and "daylight" or "game"
        owner[src] = w
    end
    return w
end

-- The Lua instructions f runs, by whose file they are in ("ours": PenUltimate UI's, "daylight", "game": the
-- fake game's), and ours by function.
function HW.cost(f)
    local out, by = { ours = 0, daylight = 0, game = 0 }, {}
    interpreted(function()
        debug.sethook(function()
            local i = debug.getinfo(2, "S")
            local w = whose(i.source)
            out[w] = out[w] + 1
            if w == "ours" then
                local k = i.source:match("[^/\\]+$") .. ":" .. i.linedefined
                by[k] = (by[k] or 0) + 1
            end
        end, "", 1)
        f()
    end)
    return out, by
end

-- About how many calls f makes on the client, by whose code makes them: { ours = { SetPoint = n, ... } }.
-- It counts capitalized names, C_Timer.After among them, and misses calls made through a guard.
function HW.calls(f)
    local out = { ours = {}, daylight = {} }
    interpreted(function()
        debug.sethook(function()
            local i = debug.getinfo(2, "Sn")
            if not i.name or not i.name:find("^%u") or whose(i.source) ~= "game" then return end
            local from = debug.getinfo(3, "S")
            local set = from and out[whose(from.source)]
            if set then set[i.name] = (set[i.name] or 0) + 1 end
        end, "c")
        f()
    end)
    for _, set in pairs(out) do
        local n = 0
        for _, v in pairs(set) do n = n + v end
        set.all = n
    end
    return out
end

return HW
