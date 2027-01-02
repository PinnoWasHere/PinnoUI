local F = require("first_login")
local stub = require("stub")

-- General's settings that draw nothing (Daylight.DrawsNothing): Daylight UI does not paint everything again for them, and
-- other addons are still told.

local QUIET = { "sounds", "soundKinds.clicks", "windowMotion", "portraitFlare", "padLootHigh", "hidePTRButton", "fadeIn",
    "fadeOpenWorldOnly", "fadeOpenWorldParts", "fadeOnFlight", "fadeAllWas", "damage.size", "damage.spread", "damage.height" }

local function settle() for _ = 1, 4 do stub.RunTimers() end end

-- Counts who hears of a General setting: Daylight UI's own painting, its modules, another addon three ways, and PenUltimate UI.
local function world()
    local DUI, ns = F.login()
    ns.mod.db.enabled = true        -- a new player has PenUltimate UI off until its setup is answered
    local n = { core = 0, module = 0, on = 0, api = 0, theirs = 0, ours = 0 }
    local function count(key) return function() n[key] = n[key] + 1 end end
    DUI.On("RepaintCore", count("core"))
    DUI.On("StyleChanged", count("on"))
    ns.API.For("SomeAddon").On("StyleChanged", count("api"))
    ns.me.On("StyleChanged", count("ours"))
    local theirs = DUI:RegisterModule("SomeAddonModule", { OnStyleChanged = count("theirs") })
    theirs.madeBy, theirs.enabled = "SomeAddon", true
    local own = DUI:RegisterModule("OwnModule", { OnStyleChanged = count("module") })
    own.madeBy, own.enabled = nil, true
    settle()
    local function set(path, value)
        for k in pairs(n) do n[k] = 0 end
        DUI:Set("general", path, value)
        settle()
        return n
    end
    return DUI, ns, set
end

local function eq(n, core, others, ours, words)
    T.eq(n.core, core, words .. ": Daylight UI's painting")
    T.eq(n.module, core, words .. ": Daylight UI's modules")
    T.eq(n.on, others, words .. ": another addon's DUI.On")
    T.eq(n.api, others, words .. ": another plugin's On")
    T.eq(n.theirs, others, words .. ": another plugin's module")
    T.eq(n.ours, ours, words .. ": PenUltimate UI")
end

T.test("a General setting that draws nothing is saved without painting everything, and other addons are told once", function()
    local DUI, _, set = world()
    for _, path in ipairs(QUIET) do
        local value = path:find("^damage") and 1.5 or path:find("Parts") and { a = true } or path == "fadeAllWas" and {}
            or path == "windowMotion" and "other" or path:find("^soundKinds") and "none"
        if not value then value = DUI:Get("general", path) ~= true end
        eq(set(path, value), 0, 1, 0, path)
        T.eq(DUI:Get("general", path), value, path .. ": saved")
    end
end)

T.test("every other General setting paints everything as Daylight UI does", function()
    local DUI, ns, set = world()
    local seen = 0
    for key, value in pairs(DUI.DB.GENERAL_DEFAULTS) do
        if not ns.Daylight.DrawsNothing(key) and not DUI.NoRepaint(key .. ".x") then
            seen = seen + 1
            eq(set(key, value), 1, 1, 1, key)
        end
    end
    T.truthy(seen > 40, "fixture: General's settings are walked")
    for _, path in ipairs({ "gridSnap", "magnet", "damage.font", "lastNames.player", "gradients.colors.MANA", "motion" }) do
        eq(set(path, DUI:Get("general", path)), 1, 1, 1, path)
    end
end)

T.test("with PenUltimate UI off Daylight UI paints everything for each of them", function()
    local _, ns, set = world()
    ns.mod.db.enabled = false
    eq(set("sounds", false), 1, 1, 1, "sounds")
end)

T.test("several at once tell the others once, and a held slider once it is let go", function()
    local DUI, _, set = world()
    DUI:Set("general", "sounds", false)
    DUI:Set("general", "portraitFlare", false)
    eq(set("fadeIn", false), 0, 1, 0, "three at once")
    DUI.Options.sliderHeld = true
    local n = set("damage.size", 1.2)
    eq(n, 0, 0, 0, "held")
    DUI.Options.sliderHeld = false
    settle()
    eq(n, 0, 1, 0, "let go")
end)
