local stub = require("stub")
local R = require("reach")
local BW = require("bagworld")
require("former_look").Use()

-- The Chromatic window's shared look on Daylight UI's Bags, Bank and Bank-and-alts viewer
-- (Study 047; docs/tasks/p3-window-reach.yaml): all three modes on bags and bank, each window
-- given back alone by its switch and on a lost version, and the bags' own function kept.

local MODES = { "grid", "categories", "list" }

local function loadBags()
    local DUI, ns = R.load(BW.world(), { bags = true })
    DaylightUI:Set("Bags", "view", "grid")
    DaylightUI:Set("Bags", "bank.view", "grid")
    stub.RunTimers()
    return DUI, ns
end

local function openBags()
    BW.OpenBags()
    T.truthy(DaylightUIBag:IsShown(), "fixture: the bags open")
    return DaylightUIBag
end

local function openBank()
    BW.OpenBank()
    T.truthy(DaylightUIBank:IsShown(), "fixture: the bank open")
    return DaylightUIBank
end

T.test("windows reach: the bags wear the shared look, give themselves back alone and on a lost version", function()
    local DUI, ns = loadBags()
    R.round(DUI, ns, "bags", openBags, R.MAJOR, function() return DaylightUINpc end)
end)

T.test("windows reach: the bank wears the shared look, gives itself back alone and on a lost version", function()
    local DUI, ns = loadBags()
    R.round(DUI, ns, "bank", openBank, R.MAJOR, function() return DaylightUIBag end)
end)

T.test("windows reach: bags and bank keep the look in all three modes, and each mode goes back as found", function()
    for _, which in ipairs({ { "bags", "view", openBags }, { "bank", "bank.view", openBank } }) do
        local id, key, open = which[1], which[2], which[3]
        for _, mode in ipairs(MODES) do
            local DUI, ns = loadBags()
            DaylightUI:Set("Bags", key, mode)
            stub.RunTimers()
            local f = open()

            -- Daylight UI's own mode switches leave its pooled pieces behind, so the baseline
            -- is taken after the same switches the dressed window gets.

            local function cycle(check)
                for _, other in ipairs(MODES) do
                    DaylightUI:Set("Bags", key, other)
                    stub.RunTimers()
                    if check then R.dressedAs(DUI, ns, f, R.MAJOR, id .. " " .. mode .. " then " .. other) end
                end
                DaylightUI:Set("Bags", key, mode)
                stub.RunTimers()
            end
            cycle(false)
            local before = R.snapOf(ns, f)
            R.set(ns, "enabled", true)
            R.dressedAs(DUI, ns, f, R.MAJOR, id .. " " .. mode)
            cycle(true)
            R.set(ns, "enabled", false)
            R.native(DUI, ns, f, id .. " " .. mode .. " off")
            R.sameSnap(before, R.snapOf(ns, f), id .. " " .. mode .. " off")
            R.noErrors()
        end
    end
end)

T.test("windows reach: the bank matches the bags, and follows the same controls", function()
    local DUI, ns = loadBags()
    R.set(ns, "enabled", true)
    local bags, bank = openBags(), openBank()
    R.set(ns, "bodyAlpha", 0.6)
    R.set(ns, "ruleAlpha", 0.2)
    for _, f in ipairs({ bags, bank }) do
        local b = ns.Windows.Body(f)
        T.near(R.vc(b.housing.well)[4], 0.6, 1e-6, f:GetName() .. " background")
        T.near(R.vc(f.rule)[4], 0.2, 1e-6, f:GetName() .. " rule")
    end
    R.set(ns, "bankOn", false)
    R.native(DUI, ns, bank, "bank off")
    T.eq(R.shell(DUI, bags):IsShown(), false, "the bags stay dressed")
    R.noErrors()
end)

T.test("windows reach: the bags keep their function: clean up sorts, the slots and buttons take clicks", function()
    local DUI, ns = loadBags()
    R.set(ns, "enabled", true)
    local f = openBags()
    stub.bags.Window.Sort()
    stub.RunTimers()
    T.eq(BW.Calls("SortBags"), 1, "clean up asked the game to sort")
    local b = ns.Windows.Body(f)
    T.falsy(b:IsMouseEnabled(), "PinnoUI's body takes no clicks")
    R.under(b, f, f:GetName())
    R.noErrors()
end)

-- In game the bag window holds a secure button, so it is protected in a fight (Daylight UI's
-- stub.lua, "a secure button inside the bag blocked the bag's own close in a fight").
T.test("windows reach: the open bags' switches in a fight touch nothing protected", function()
    local DUI, ns = loadBags()
    rawset(CreateFrame("Button", nil, DaylightUIBag), "__protected", true)
    local f = openBags()
    stub.secure = true
    stub.EnterCombat()
    R.set(ns, "enabled", true)
    T.truthy(stub.ProtectedTree(f), "fixture: the bag window is protected")
    R.set(ns, "bodyAlpha", 0.5)
    R.set(ns, "bagsOn", false)
    R.set(ns, "bagsOn", true)
    T.eq(stub.lockErrors or 0, 0, "nothing protected touched")
    stub.LeaveCombat()
    stub.RunTimers()
    stub.secure = false
    T.near(R.vc(ns.Windows.Body(f).housing.well)[4], 0.5, 1e-6, "dressed")
    R.noErrors()
end)

T.test("windows reach: the bank-and-alts viewer takes the shared look and its own switch", function()
    local DUI, ns = loadBags()
    local V = stub.bags.Viewer
    local f = DaylightUIBagViewer
    T.truthy(f, "fixture: the viewer is built")
    f:Show()
    local before = R.snapOf(ns, f)
    R.set(ns, "enabled", true)
    R.dressedAs(DUI, ns, f, R.MAJOR, "viewer")
    R.set(ns, "viewerOn", false)
    R.native(DUI, ns, f, "viewer off")
    R.sameSnap(before, R.snapOf(ns, f), "viewer off")
    T.truthy(V, "fixture: the viewer module")
    R.noErrors()
end)
