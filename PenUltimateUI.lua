-- PenUltimate UI: construction-first visual art for Daylight UI, a look of its own.
-- Registers the plugin. Render draws, Style holds tokens, colors and text roles, Media names files.

local ADDON, ns = ...

local DUI = rawget(_G, "DaylightUI")
local API = type(DUI) == "table" and DUI.API
if type(API) ~= "table" or type(DUI.RegisterPlugin) ~= "function" then return end
if ns.Renamed.waits then return end          -- the addon of an old name still runs (Renamed.lua)

-- The oldest Daylight UI PenUltimate UI runs on: the newest one at each release of PenUltimate UI (D29). Raised with tests/pin.lua.
local OLDEST = { 3, 4 }

-- Whether Daylight UI is older. One that names no version is not known to be.
local function older()
    local major, minor = tostring(C_AddOns.GetAddOnMetadata("DaylightUI", "Version")):match("^(%d+)%.(%d+)")
    major, minor = tonumber(major), tonumber(minor)
    if not major then return false end
    return major < OLDEST[1] or major == OLDEST[1] and minor < OLDEST[2]
end

-- A release of Daylight UI can leave its API number as it was, so an older one is asked for an API it does not have: Daylight UI then keeps
-- the plugin off and tells the player to update Daylight UI.
local plugin = DUI:RegisterPlugin(ADDON, {
    needs = { 1, older() and type(API.minor) == "number" and API.minor + 1 or 32 },
    color = "d5b47c",
    short = "PUUI",
    blurb = "PenUltimate UI: construction-first visual art, a look of its own for Daylight UI.",
})
if not plugin or plugin.off or API.major ~= 1 then return end   -- Daylight UI tells the player why a plugin is off

ns.DUI = DUI
ns.API = API
ns.me = API.For(ADDON)
ns.ready = true

-- The namespace is global so the developer addon (PenUltimateUI_Dev) can attach ns.Dev.
_G.PenUltimateUI = ns

local function secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end

-- Reports a refused secret by guard name. It does nothing in the shipped build; the developer
-- addon replaces it with a counter.
function ns.Guarded() end

-- Settings from the player's profile, or the defaults before the module is on. A secret table
-- on the way is never indexed: the read is nil. The value itself may be secret. ns.Linked
-- holds how the settings Global appearance has read, by key (Links.Registered fills it).
ns.Linked = {}
local function defaultOf(key)
    local d = ns.DEFAULTS
    for part in key:gmatch("[^%.]+") do d = type(d) == "table" and d[part] or nil end
    return d
end

function ns.Get(key)
    local db = ns.mod and ns.mod.db or ns.DEFAULTS
    local v = db
    for part in key:gmatch("[^%.]+") do
        if type(v) ~= "table" or secret(v) then
            if secret(v) then ns.Guarded("Get") end
            return nil
        end
        v = v[part]
    end
    local linked = ns.Linked[key]
    if linked then return linked(db, v) end
    if type(v) == "table" and not secret(v) and ns.Palette then return ns.Palette.Read(v, defaultOf(key)) end
    return v
end

-- Whether the switch at key is on: true only for a plain true. A secret is never compared.
function ns.IsOn(key)
    local v = ns.Get(key)
    if secret(v) then
        ns.Guarded("IsOn")
        return false
    end
    return v == true
end

-- Whether PenUltimate UI and its module name are both switched on, each a plain true, as
-- ns.IsOn("enabled") and ns.IsOn(name .. ".enabled") read them. Plain table reads with no key
-- parsing, since module predicates run on every frame of some pages. A secret is never indexed
-- or compared.
function ns.ModuleOn(name)
    local db = ns.mod and ns.mod.db or ns.DEFAULTS
    if type(db) ~= "table" or secret(db) then return false end
    local on = db.enabled
    if secret(on) or on ~= true then return false end
    local m = db[name]
    if type(m) ~= "table" or secret(m) then return false end
    on = m.enabled
    return not secret(on) and on == true
end

-- The switch at key: its plain true or false, else default (missing, secret or not a switch).
function ns.Switch(key, default)
    local v = ns.Get(key)
    if secret(v) or type(v) ~= "boolean" then return default end
    return v
end
