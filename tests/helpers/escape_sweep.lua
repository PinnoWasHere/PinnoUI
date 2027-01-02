local stub = require("stub")
local D = require("lag_drag")

-- Every number box and color on module's Settings pages, through its own path from untouched
-- settings: a number typed then Escape, a color picked in the game's picker then Cancel. The whole
-- saved profile is as it was, key by key, and the live frames draw what they drew. A number box
-- or color with no undo (o.keep) fails, live or resting.

local UNITS = { player = true, target = true, targettarget = true, focus = true, focustarget = true, pet = true, arena = true }

-- The Daylight UI modules a page's own rows need, on top of the info panel and the chat.
local NEEDS = { plates = { nameplates = true }, actionbars = { actionbars = true }, buffs = { buffs = true },
    totems = { actionbars = true }, banners = { qol = true, quests = true }, tooltips = { tooltip = true },
    windows = { quests = true } }

local function mob(name, class, player)
    return { name = name, class = class, isPlayer = player, health = 640, maxHealth = 1000, pct = 64, mana = 300,
        maxMana = 500, power = 30, maxPower = 100, powerType = 0, powerToken = "MANA", level = 60, reaction = player and 5 or 2,
        guid = (player and "Player-1-0000" or "Creature-0-1-1-1-1-0000") .. name:upper() }
end

-- off: the page's switch, saved off before the login, so nothing of it is ever made.
local function world(module, off)
    local opts = { module = true, infopanel = true, chat = true, login = not off, before = function()
        stub.SetScreen(2560, 1440, 0.64)
        stub.units.target = mob("Sapper", "WARRIOR", false)
        stub.units.targettarget = mob("Briscol", "SHAMAN", true)
        stub.units.focus = mob("Frost", "MAGE", true)
        stub.units.focustarget = mob("Briscol", "SHAMAN", true)
        stub.units.pet = mob("Dusk", "WARRIOR", false)
        stub.units.arena1 = mob("Dalinar", "WARRIOR", true)
    end }
    for k, v in pairs(NEEDS[module] or {}) do opts[k] = v end
    local DUI, ns = stub.LoadPlugin(opts)
    if off then
        local modules = DUI.DB.Active().modules
        modules.PenUltimateUI = modules.PenUltimateUI or {}
        DUI.DB.SetPath(modules.PenUltimateUI, off, false)
        stub.FireEvent("PLAYER_LOGIN")
    end
    DUI:Set("InfoPanel", "meter.enabled", true)
    DUI:Set("InfoPanel", "threat.enabled", true)
    for _, m in ipairs({ "meter", "threat", "chat", "xp", "party", "raid", "minimap", "buffs", "totems", "plates",
        "combo", "actionbars" }) do
        if module ~= "general" and m .. ".enabled" ~= off then ns.Daylight.SetOwn(m .. ".enabled", true) end
    end
    if UNITS[module] then ns.Daylight.SetOwn(module .. ".enabled", true) end

    -- The first time a bar loses a button, Daylight UI hides an empty frame on it for good, with PenUltimate UI off too.

    if module == "actionbars" then
        local all = DUI:Get("ActionBars", "bars.main.icons")
        DUI:Set("ActionBars", "bars.main.icons", 1)
        DUI:Set("ActionBars", "bars.main.icons", all)
    end
    for _ = 1, 3 do stub.RunTimers() end
    return DUI, ns
end

local function deep(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in next, v do t[k] = deep(x) end
    return t
end

local function text(v)
    if type(v) ~= "table" then return tostring(v) end
    local out = {}
    for k, x in next, v do out[#out + 1] = tostring(k) .. "=" .. text(x) end
    table.sort(out)
    return "{" .. table.concat(out, ",") .. "}"
end

-- Whether a and b hold the same keys and values.
local function same(a, b)
    for k, v in next, a do
        local w = rawget(b, k)
        if v ~= w and not (type(v) == "table" and type(w) == "table" and same(v, w)) then return false end
    end
    for k in next, b do if rawget(a, k) == nil then return false end end
    return true
end

-- The saved keys that differ between a and b, as "path: was -> is".
local function changes(a, b, path, out)
    if same(a, b) then return out end
    for k, v in next, a do
        local w = rawget(b, k)
        if type(v) == "table" and type(w) == "table" then
            changes(v, w, path .. tostring(k) .. ".", out)
        elseif v ~= w then
            out[#out + 1] = path .. tostring(k) .. ": " .. text(v) .. " -> " .. text(w)
        end
    end
    for k, w in next, b do
        if rawget(a, k) == nil then out[#out + 1] = path .. tostring(k) .. ": nothing -> " .. text(w) end
    end
    return out
end

-- Settings Daylight UI 3.4 draws again one repaint late: a frame it sizes before its new scale or corners are on it keeps
-- the last size. Its own DUI:Set, with PenUltimate UI off, leaves the same widgets, so only what is saved is compared.
local LATE = { ["general / Daylight UI scale"] = true, ["general / Corner rounding"] = true }

local TYPED = { slider = true, stepper = true }

-- One gesture on control c, abandoned. True when it wrote.
local function abandon(c, picker, nth, wrote)
    local o = c.o
    if TYPED[c.kind] then
        local v, step = o.get(), (o.step or 1) * (3 + nth)
        local to = v + step <= (o.max or 1e9) and v + step or v - step
        if to < (o.min or to) then to = v == o.min and o.max or o.min end
        c.field:SetFocus()
        c.field:SetText(tostring(to))
        c.field:GetScript("OnTextChanged")(c.field, true)
        D.watch.frame()
        local did = wrote()
        c.field:GetScript("OnEscapePressed")(c.field)
        return did
    end
    c.hit:GetScript("OnClick")(c.hit)
    picker:Move(0.11 * nth, 0.42, 0.33)
    D.watch.frame()
    local did = wrote()
    picker:Cancel()
    return did
end

-- least: the fewest controls the pages must hold. from and to: the tabs swept, all by default; a
-- page split between files names a last tab past its end, so a new tab is swept too. look and
-- setup(ns): a state chosen first, for controls that act only in it; only what is saved is compared
-- then, since the header band's tabs are new frames at each layout. off: the page's switch, off since the login.
return function(module, least, from, to, look, setup, off)
    local what = (from and (", tabs %d to %d"):format(from, to) or "") .. (look and ", in " .. look .. "," or "")
    T.test("escape: every number box and color on the " .. module .. " pages" .. what .. " puts back exactly what was saved,"
        .. " and the live frame", function()
        D.watch.track()
        local DUI, ns = world(module, off)
        if setup then setup(ns) end
        local picker = stub.ColorPicker()
        ns.Workspace.Escape = function() end
        ns.Workspace.Open(module)
        local win = ns.Workspace.Window()
        for _ = 1, 40 do D.watch.frame() end
        local seen, wrote, bad, idle = 0, 0, {}, {}
        for tab = 1, #T.sections(win) do
            if not from or (tab >= from and tab <= to) then
                ns.Workspace.SelectTab(tab)
                D.watch.frame()
                local quiet = D.watch.noise(3)

                -- Daylight UI saves an empty lock list the first time it moves a piece (Movers.Locked), which locks nothing.

                local general = DUI.DB.General()
                general.frameLocks = general.frameLocks or {}
                local base = deep(DUI.DB.Active())
                local function dirty() return not same(base, DUI.DB.Active()) end
                for _, row in ipairs(win.page.rows or {}) do
                    local list = {}
                    for _, c in ipairs(row.controls or {}) do
                        list[#list + 1] = c

                        -- A slider with a color square (o.tint) is two gestures.

                        if type(c) == "table" and c.tint then list[#list + 1] = c.tint; c.tint.label = c.label end
                    end
                    for _, c in ipairs(list) do
                        if type(c) == "table" and c.o and (TYPED[c.kind] or c.kind == "swatch") then
                            local name = tab .. " / " .. tostring(c.label and T.label(c)) .. (c.kind == "swatch" and " color" or "")
                            seen = seen + 1
                            if not c.o.keep then bad[#bad + 1] = name .. ": no undo (o.keep)" end

                            -- A resting control takes the gesture too: its keys are as real.
                            local off, hidden = c.o.disabled, c.o.hidden
                            c.o.disabled, c.o.hidden = nil, nil
                            local stale
                            for nth = 1, 2 do
                                local touched = D.watch.begin()
                                local did = abandon(c, picker, nth, dirty)
                                D.watch.frame()
                                D.watch.frame()
                                stale = D.watch.stale(touched, win, quiet)

                                -- A color that eases back gets the time to land.
                                if setup then stale = {} end
                                if #stale > 0 then
                                    for _ = 1, 40 do D.watch.frame() end
                                    stale = D.watch.stale(touched, win, quiet)
                                end
                                D.watch.finish()
                                if nth == 1 then
                                    if did then wrote = wrote + 1 else idle[#idle + 1] = name end
                                end
                                local list = changes(base, DUI.DB.Active(), "", {})
                                if #list > 0 then
                                    bad[#bad + 1] = name .. ": " .. table.concat(list, "; ", 1, math.min(3, #list))
                                    base = deep(DUI.DB.Active())
                                    break
                                end
                                if #stale == 0 then break end
                            end
                            if LATE[module .. " / " .. tostring(c.label and T.label(c))] and c.kind ~= "swatch" then
                                if #stale == 0 then bad[#bad + 1] = name .. ": in LATE, and draws its value again" end
                            elseif #stale > 0 then bad[#bad + 1] = name .. ": the live frame draws another value (" .. stale[1] .. ")" end
                            c.o.disabled, c.o.hidden = off, hidden
                        end
                    end
                end
            end
        end
        print(("  escape %s: %d controls, %d saved while typed or picked; not saved: %s"):format(module, seen, wrote,
            table.concat(idle, ", ")))
        T.truthy(seen >= least, module .. ": controls found, " .. seen)
        T.eq(#bad .. "\n  " .. table.concat(bad, "\n  "), "0\n  ")
    end)
end
