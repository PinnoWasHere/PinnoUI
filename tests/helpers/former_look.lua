local stub = require("stub")

-- Loads PenUltimate UI with the settings of the look before the comic look: Former.lua's values, and off
-- every piece that look had not. The tests of a file that asks for it (Look.Use()) check what those
-- settings draw and how they behave; the comic look has its own tests (test_comic_look.lua).

local Look = {}

local OFF = {}
for _, k in ipairs({ "tone.alpha", "fade.alpha", "shine.alpha", "slant.alpha", "keyline.alpha", "plate.alpha" }) do
    OFF[k], OFF["power." .. k] = 0, 0
end
for _, k in ipairs({ "castBurst.on", "castDots.on", "eyes.on", "rail.box.on" }) do OFF[k] = false end
OFF["auraLook.style"] = "quiet"
OFF["health.tail"], OFF["power.tail"], OFF["power.mode"] = 0, 0, "chromatic"

local OFF_STORES = { general = { ["panel.barEnd"] = false, ["panel.slant"] = false, ["panel.buttonMotion"] = false, ["panel.tag"] = false, ["panel.keylineOpacity"] = 0 } }

local OFF_MODULE = {
    actionbars = { borderSize = 2, style = "plain" },
    buffs = { look = "daylight" },
    plates = { toneAlpha = 0, fadeAlpha = 0, shineAlpha = 0, slantAlpha = 0, keylineAlpha = 0, levelOn = "text" },
    portraits = { enabled = false, keylineAlpha = 0 },
    windows = { dropAlpha = 0, keylineAlpha = 0 },
}

local function copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in next, v do t[k] = copy(x) end
    return t
end

local function put(t, values)
    for k, v in next, values or {} do
        if rawget(t, k) == nil then rawset(t, k, copy(v)) end
    end
end

-- Of the windows, that look had the Character window alone built to a drawing. The others shared one look.
local function windows(Style)
    Style.WINDOW.drawn = { character = true }
    local surface = Style.WindowSurface
    function Style.WindowSurface(id) return (id == "character" or id == "tracker" or id == "card") and surface(id) or nil end
end

local function dress(ns)
    local F, C, M = ns.Former, ns.Style.COMIC, ns.Style.M028
    windows(ns.Style)
    for k, v in next, M.reactions do C.reactions[k] = v end
    for k, v in next, M.resources do C.resources[k] = v end

    -- A new profile's windows lose what a default had filled in: they keep that look's values.

    local settle = ns.Links.Settle
    function ns.Links.Settle(id, t, ...)
        settle(id, t, ...)
        if id == "windows" then put(t, F.MODULE.windows) end
    end

    -- A profile is dressed where Former.Bring would bring it up to date.

    function F.Bring(settings)
        if type(settings) ~= "table" or rawget(settings, "comic") == 1 then return end
        for _, set in ipairs({ F.MODULE, OFF_MODULE }) do
            for family, was in next, set do
                local t = rawget(settings, family) or {}
                rawset(settings, family, t)
                for k, v in next, was do
                    ns.DEFAULTS[family][k] = copy(v)
                    rawset(t, k, copy(v))
                end
            end
        end
        local all = rawget(settings, "instances") or {}
        rawset(settings, "instances", all)
        local function store(id)
            all[id] = all[id] or {}
            return all[id]
        end
        for id, was in next, F.STORES do
            local t = store(id)
            put(t, was)
            if id == "party" or getmetatable(was) or id:find("^raid") then put(t, OFF) end
            if getmetatable(was) then put(t, F.UNIT) end
        end
        for id, off in next, OFF_STORES do put(store(id), off) end

        -- A shared text size counts as the player's once it is stored; this look had none.

        for _, k in ipairs({ "text.body", "text.heading", "text.number" }) do store("general")[k] = nil end
        rawset(settings, "comic", 1)
    end
end

-- The meter's and the threat window's sizes, texts and header of that look, as their defaults.
local function sizes(ns)
    local M, H, S = ns.Meter, ns.Threat, ns.Style
    local rows = { rowHeight = 16, rowGap = 3, textSize = 12, valueSize = 12 }
    local text = { pad = 6, titleSize = 11, titleFont = "pinlineHeading", titleCase = "upper", outline = "", edge = 1 }
    for _, t in ipairs({ M.DEFAULTS, H.DEFAULTS }) do
        for _, set in ipairs({ rows, text }) do for k, v in next, set do t[k] = v end end
    end
    for _, t in ipairs({ M.ROW_STYLES.chromatic, H.ROW_STYLES.chromatic }) do for k, v in next, rows do t[k] = v end end
    M.DEFAULTS.w, M.DEFAULTS.h, H.DEFAULTS.w, H.DEFAULTS.dockW = 300, 181, 240, 200
    for _, k in ipairs({ "totalsLabel.size", "totalsShareLabel.size" }) do M.DEFAULTS[k] = 9 end
    for _, k in ipairs({ "totalsValue.size", "totalsShare.size" }) do M.DEFAULTS[k] = 13 end
    M.TOTALS.below, M.FIGHT_SHARE, S.METER_CHROMATIC.inset = 12, 1, 4
    for k, v in next, { head = 21, titleGap = 9, titleX = 1, below = 3 } do ns.Panel.BODY[k] = v end
end

-- For the rest of the running test file (run.lua clears it for the next).
function Look.Use()
    stub.pluginLoaded = function(ns)
        sizes(ns)
        dress(ns)
    end
end

-- The comic look with every window but Character in the look the windows share, which the settings' sample window shows.
function Look.Shared()
    stub.pluginLoaded = function(ns) windows(ns.Style) end
end

-- Those sizes alone, in the comic look.
function Look.Sizes() stub.pluginLoaded = sizes end

-- The comic look with Quiet Helpful aura icons as the default, for the tests of that look.
function Look.Quiet()
    stub.pluginLoaded = function(ns)
        for _, at in ipairs({ ns.Player, ns.PlayerAuras }) do at.DEFAULTS["auras.look"] = "quiet" end
        for _, at in ipairs({ ns.Party, ns.Raid }) do at.DEFAULTS["auraLook.style"] = "quiet" end

        -- The units built on the player's defaults build theirs again.

        ns.Player.keysAdded = ns.Player.keysAdded + 1
    end
end

return Look
