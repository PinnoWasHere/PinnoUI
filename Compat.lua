-- What the player is told when a part of PenUltimate UI's look does not fit the Daylight UI that runs (D28; docs/tasks/newer-daylight.yaml).
-- Daylight.Fit judges the parts. A line in chat names the ones that stay Daylight UI's, once a version of Daylight UI, and the switch of
-- each says the same. A part that goes off in play is given back here. Nothing is said while everything works.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Layout = ns.Daylight, ns.Style, ns.Layout
local Fit = Daylight.Fit

local Compat = {}
ns.Compat = Compat

-- The settings window's store, which no profile holds, and its key for what was said: "3.1.0 slots buttons".
local SAID = "fitSaid"

-- The windows whose switches (Style.WindowSwitch) turn a part on. Any other part of the windows' follows the one named Windows.
local WINDOWS = {
    character = { "character" }, quests = { "journal", "tracker", "details", "card" }, npc = { "npc" }, craft = { "craft" }, book = { "book" },
    guild = { "guild" }, social = { "social" }, bags = { "bags", "bank", "viewer" }, slots = { "bags", "bank", "viewer" }, map = { "map" },
    windows = {}, lines = {},
}
for i, w in ipairs(Style.WINDOW.switches) do WINDOWS.windows[i], WINDOWS.lines[i] = w[1], w[1] end
local OTHER = { "other" }

-- Whether the player's settings ask for part id.
local function wanted(id)
    local banner = id:match("^banner%.(.+)$")
    if banner then return ns.ModuleOn("banners") and ns.Banners.Get(banner .. "On") == true end
    if id == "accent" then return ns.IsOn("enabled") end
    if id == "afk" then return ns.ModuleOn("afk") and Daylight.Setting("QoL", "afkScreen") ~= false end
    if id == "databar" then return ns.IsOn("enabled") and Daylight.Setting("InfoPanel", "databar.enabled") == true end
    if not ns.ModuleOn("windows") then return false end
    if id == "tooltips" then return ns.ModuleOn("tooltips") end
    for _, w in ipairs(WINDOWS[id] or OTHER) do
        if ns.Switch("windows." .. Style.WindowSwitch(w), true) then return true end
    end
    return false
end

local function joined(list)
    if #list < 2 then return list[1] end
    return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list]
end

-- What to call part id while it does not work, or only some of it does; nil while all of it works.
local function missing(id)
    if Fit.Off(id) then return Fit.Words(id) end
    return Fit.Partly(id) and "some of " .. Fit.Words(id) or nil
end

-- == The line in chat ==

-- The parts named for this version already, as a set.
local function named()
    local s = Layout.Peek(ns.Workspace.KEY)
    local v = s and rawget(s, SAID)
    if ns.Windows.Secret(v) or type(v) ~= "string" then return {} end
    local out, version = {}, nil
    for word in v:gmatch("%S+") do
        if version then out[word] = true else version = word end
    end
    return version == Fit.Version() and out or {}
end

-- Names in chat the parts that do not work and were not named for this version yet.
function Compat.Tell()

    -- Daylight.StoodDown says in chat why PenUltimate UI is off, which it has said by now.

    if not ns.mod or Daylight.Import.module then return end
    local had, words, list = named(), {}, { Fit.Version() }
    for _, p in ipairs(Fit.PARTS) do
        local id = p[1]
        local word = not had[id] and wanted(id) and missing(id) or nil
        if word then words[#words + 1] = word end
        if had[id] or word then list[#list + 1] = id end
    end
    if #words == 0 then return end
    ns.Workspace.Save(SAID, table.concat(list, " "))
    local many = #words > 1
    ns.Say(("This PenUltimate UI was not made for Daylight UI %s. Daylight UI draws %s until an update of PenUltimate UI brings %s back: %s. Nothing is broken.")
        :format(Fit.Version(), many and "these parts" or "this part", many and "them" or "it", joined(words)), "warn")
end

local due = false
local function soon()
    if due then return end
    due = true
    C_Timer.After(0, function()
        due = false
        Daylight.Run(Compat.Tell)
    end)
end

-- == On a switch ==

-- Why the switch of these parts rests, or nil: every one of them stays Daylight UI's.
function Compat.Why(...)
    if select("#", ...) == 0 then return nil end
    for i = 1, select("#", ...) do if not Fit.Off((select(i, ...))) then return nil end end
    return ("This PenUltimate UI was not made for Daylight UI %s. Daylight UI draws this until an update of PenUltimate UI brings it back."):format(Fit.Version())
end

-- What the tooltip of switch id (Style.WINDOW.switches) adds while some of the parts it turns on do not work, or "".
function Compat.But(id)
    local words = {}
    local function turns(part)
        for _, w in ipairs(WINDOWS[part] or OTHER) do if Style.WindowSwitch(w) == Style.WindowSwitch(id) then return true end end
        return false
    end
    for _, p in ipairs(Fit.PARTS) do
        if p.of and p[1] ~= "lines" and turns(p[1]) then words[#words + 1] = missing(p[1]) end
    end
    if #words == 0 then return "" end
    return (" This PenUltimate UI was not made for Daylight UI %s, which draws %s itself until an update."):format(Fit.Version(), joined(words))
end

-- == A part that went off in play ==

Fit.changed = function()
    if ns.WindowInsides.On() then ns.WindowInsides.Stop() end
    for _, name in ipairs({ "Windows", "Shells", "WindowButtons", "WindowControls", "WindowInsides", "RollCards", "Tooltips", "Banners", "HeadLook", "TimelineLook", "DataBar" }) do
        Daylight.Run(ns[name].Apply)
    end
    Daylight.Run(ns.Minimap.FitQuests)
    Daylight.HoldAccent(ns.IsOn("enabled"))
    Daylight.Run(ns.Workspace.Refresh)
    soon()
end

-- A switch turned on can ask for a part nothing was said of.
Daylight.Windows.OnSetting(function(scope, path)
    if type(path) == "string" and (path:find("enabled$") or scope == "PenUltimateUI" and path:find("On$")) then soon() end
end)
ns.me.On("Login", soon)
