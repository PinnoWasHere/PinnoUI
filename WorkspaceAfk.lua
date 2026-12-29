-- The AFK screen page (docs/tasks/afk-screen.yaml): whether Daylight UI's AFK screen is drawn as a comic page, which form, its sizes and
-- time, then each layer's color and opacity, made from Style.AFK.layers. Whether the screen shows at all is Daylight UI's own setting
-- (Workspace.Consumed). Opening the page writes nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Daylight, Style = ns.Workspace, ns.Controls, ns.Daylight, ns.Style
local DA, get = Daylight.Afk, ns.AfkLook.Get

local function changed() Workspace.Refresh() end
local function why() return ns.Compat.Why("afk") end
local function resting() return why() ~= nil end

local function own(key)
    local path, default = "afk." .. key, ns.DEFAULTS.afk[key]
    local function set(v)
        Daylight.SetOwn(path, v)
        changed()
    end
    local function isDefault()
        local v = get(key)
        if type(v) ~= "table" then return v == default end
        return v[1] == default[1] and v[2] == default[2] and v[3] == default[3]
    end
    return set, { isDefault = isDefault, run = function() set(type(default) == "table" and { unpack(default) } or default) end },
        Workspace.OwnKeep(path, changed)
end

local function switch(parent)
    local set, reset = own("enabled")
    return Controls.Check(parent, { label = "PinnoUI AFK screen", disabled = resting, reason = why,
        desc = "Daylight UI's AFK screen as a comic page. When it shows, what it says and what ends it stay Daylight UI's. Off gives Daylight UI's "
            .. "look back at once.",
        get = function() return get("enabled") end, set = function(v) set(v == true) end, reset = reset })
end

local function form(parent)
    local set, reset = own("form")
    return Controls.Dropdown(parent, { label = "AFK screen form", choices = function() return Style.AFK.forms end,
        desc = "Splash page shows your class's figure behind your name. Page strip runs along the bottom with your class's eyes and leaves the "
            .. "world in view.",
        get = function() return get("form") end, set = set, reset = reset })
end

local function share(key, label, lo, hi, desc)
    return function(parent)
        local set, reset, keep = own(key)
        return Controls.Slider(parent, { label = label, min = lo, max = hi, step = 1, unit = "%", desc = desc,
            get = function() return get(key) * 100 end, set = function(v) set(v / 100) end, keep = keep, reset = reset })
    end
end

local function time(parent)
    local set, reset, keep = own("time")
    return Controls.Slider(parent, { label = "Slide in time", min = 0, max = 1, step = 0.05, unit = "s",
        desc = "How long each piece takes to slide in. They follow one another. 0 shows them all at once.",
        get = function() return get("time") end, set = set, keep = keep, reset = reset })
end

local function try(parent)
    return Controls.Action(parent, { label = "Show it now", run = DA.Try, disabled = function() return not DA.Available() or InCombatLockdown() end,
        reason = function() return InCombatLockdown() and "It never shows in a fight." or why() or "That module of Daylight UI's is off." end,
        desc = "Shows the AFK screen until you press a key." })
end

local shows = Workspace.Consumed("QoL", "afkScreen", { label = "Show an AFK screen", kind = "toggle",
    reason = function() return not Daylight.SettingInfo("QoL", "afkScreen") and "That module of Daylight UI's is off." or nil end })

-- A layer's row: its color, and its opacity where it has one. A color picked for a layer that follows the class ends that.
local function layer(l)
    local key = l[1]
    return function(parent)
        local setColor, resetColor, keepColor = own(key .. "Color")
        local setSource, resetSource, keepSource
        if l[5] then setSource, resetSource, keepSource = own(key .. "Source") end
        local tint = {
            get = function()
                local c = Style.AfkLayer(get, l, ns.WorkspacePreview.OwnClass())
                return { c[1], c[2], c[3] }
            end,
            set = function(v)
                setColor({ v[1], v[2], v[3] })
                if setSource and get(key .. "Source") ~= "custom" then setSource("custom") end
            end,
            keep = function()
                local c, s = keepColor(), keepSource and keepSource()
                if not c or keepSource and not s then return nil end
                return { undo = function()
                    local ok = c.undo()
                    if s then ok = s.undo() and ok end
                    return ok
                end }
            end,
        }
        local resets = { resetColor, resetSource }
        local desc = l[5] and "Follows your class until you pick a color." or nil
        local function reset()
            return { isDefault = function()
                for _, r in pairs(resets) do if not r.isDefault() then return false end end
                return true
            end, run = function()
                for _, r in pairs(resets) do r.run() end
            end }
        end
        if not l[4] then
            return Controls.Swatch(parent, { label = l[2] .. " color", get = tint.get, set = tint.set, keep = tint.keep, reset = reset() })
        end
        local set, resetAlpha, keep = own(key .. "Alpha")
        resets[3] = resetAlpha
        return Controls.Slider(parent, { label = l[2] .. " (%)", min = 0, max = 100, step = 1, desc = desc, tint = tint,
            get = function() return get(key .. "Alpha") * 100 end, set = function(v) set(v / 100) end, keep = keep, reset = reset() })
    end
end

local screen = {
    "Screen",
    { shows, form },
    { time, try },
    "Sizes",
    { share("FigureSize", "Figure size", 50, 150, "Splash page only."), share("NameSize", "Name size", 50, 150) },
    { share("ClockSize", "Clock size", 50, 150), share("TextSize", "Text size", 70, 150) },
}

local colors, row = { "Colors and opacity" }, nil
for i, l in ipairs(Style.AFK.layers) do
    if i % 2 == 1 then
        row = {}
        colors[#colors + 1] = row
    end
    row[#row + 1] = layer(l)
end

local rows = Workspace.Binder({ store = function() return {} end, missing = function() return false end, changed = changed, set = function() end,
    defaults = {} }).rows
local draw = ns.WorkspaceAfkPreview.Draw

Workspace.AddModule({
    id = "afk", label = "AFK screen", subtitle = "Daylight UI's AFK screen as a comic page",
    enabled = "afk.enabled", switch = switch,
    tabs = { { id = "screen", label = "Screen", rows = rows(screen), specimen = draw }, { id = "colors", label = "Colors", rows = rows(colors), specimen = draw } },
    preview = { note = "afk" },
})
