local stub = require("stub")
local H = require("pu_harness")
local I = require("isolation")
local U = require("unit_parity")
local G = require("group_parity")
local T = rawget(_G, "T")

-- The Player, Target, Party, Raid and Portraits previews touch nothing live (docs/tasks/preview-integrate.yaml), by
-- the walker and the counters of isolation.lua. While a page opens and its preview is drawn again for a new style,
-- glow and scale, no draw reads or asks the client anything about the player's game, and Daylight UI holds what it
-- held. With Settings closed the same changes reach no region of a preview, and nothing of ours still listens.

local M = {}

-- Daylight UI's tables by region that it only looks a region up in (Style.lua, Gradients.lua): nothing walks them.
-- Its lists of what it paints again (shells, bars, texts, animated bars, border glows, palette colors) are not here.
local KEYED = {}
for _, k in ipairs({ "fillOver", "fillMask", "overMask", "sameOf", "insideMask", "insideOn", "fillColors", "fillStops", "stopsBar",
    "gradientColors", "ringMasks", "ringHoles", "shellOf", "slantOf", "clipOf", "masksOf" }) do KEYED[k] = true end

-- What Daylight UI works out once and keeps, and its counts of its own work.
local KEPT = { "layoutCount", "families", "familyCount", "ourFamily", "durationFormatters", "shadowColors", "restKept", "dispelSets", "specs",
    "wantMasks", "softStops", "stopsOf", "shellPair", "classPair", "wideDigit", "partsOf", "groupIndex.gen" }

-- The player's own name, class and level, which the Player's preview shows (WorkspacePlayer.lua WP.FIXTURE).
local OWN = { UnitName = true, UnitFullName = true, UnitClass = true, UnitLevel = true }

local function keyed(path)
    local name = path:match("%^([%w_]+)%.<region>") or path:match("%^([%w_]+)$")
    return name ~= nil and KEYED[name] == true
end
local function kept(line)
    if keyed((line:gsub(": .*", ""))) then return true end
    for _, k in ipairs(KEPT) do if line:find(k, 1, true) then return true end end
    return false
end

-- Every field of every region under root, as { [region] = text }.
local function drawn(root)
    local out = {}
    local function value(v, depth)
        if type(v) ~= "table" then return type(v) == "function" and "f" or tostring(v) end
        if rawget(v, "__type") or depth > 3 then return "t" end
        local t = {}
        for k, x in next, v do t[#t + 1] = (type(k) == "table" and "t" or tostring(k)) .. "=" .. value(x, depth + 1) end
        table.sort(t)
        return "{" .. table.concat(t, " ") .. "}"
    end
    local function walk(f)
        local t = {}
        for k, v in next, f do
            if type(k) == "string" and k ~= "__parent" and k ~= "__children" and k ~= "__regions" then t[#t + 1] = k .. "=" .. value(v, 0) end
        end
        table.sort(t)
        out[f] = table.concat(t, "\n")
        for _, c in ipairs({ f:GetChildren() }) do walk(c) end
        if f.GetRegions then
            for _, r in ipairs({ f:GetRegions() }) do walk(r) end
        end
    end
    walk(root)
    return out
end

-- The fields that are not the same in a and b, "Texture: __color ...", each once.
local function moved(a, b)
    local seen, out = {}, {}
    for f, was in pairs(a) do
        local now = b[f]
        if now ~= was then
            local old = {}
            for line in was:gmatch("[^\n]+") do old[line] = true end
            for line in (now or "gone"):gmatch("[^\n]+") do
                local field = tostring(rawget(f, "__type")) .. ": " .. line:match("^[^=]*")
                if not old[line] and not seen[field] then seen[field], out[#out + 1] = true, field end
            end
        end
    end
    table.sort(out)
    return out
end

local function watchers(ns) return #H.need(ns.Layout.Watch, "watchers", "Layout.Watch") end

M.keyed, M.drawn, M.moved, M.watchers = keyed, drawn, moved, watchers

-- The style, glow and scale changes, n picking other values each time.
local function restyle(w, n)
    local odd = n % 2 == 1
    for _, s in ipairs({ { "glow", odd and "neon" or "soft" }, { "glowColor", odd and "accent" or "border" }, { "glowPx", 6 + n },
        { "accent", odd and "gradient" or "class" }, { "cornerPx", 3 + n }, { "fontScale", 1 + n / 20 }, { "barTexture", odd and "glass" or "silk" },
        { "scale", odd and 0.9 or 1.1 } }) do
        w.DUI:Set("general", s[1], s[2])
        stub.RunTimers()
    end
    w.DUI:Set("UnitFrames", "casts.spellColors", { { name = "Fire Blast", color = { 0.1 * n, 0.5, 0.2 } } })
    for _, key in ipairs({ w.ns.Player.KEY, w.ns.Player.Target.key, "party", "raid" }) do
        local mover = w.ns.Layout.MoverKey(key)
        w.ns.Daylight.Mover.SetPieceScale(mover, odd and 0.8 or 1.2)
        w.DUI.Fire("MoverApplied", mover)
    end
    for _ = 1, 4 do stub.RunTimers() end
end

-- page: { id, tab, load(), setup(w) }.
function M.page(page)
    local id, tab = page[1], page[2]
    T.test(("preview isolation: %s / %s touches nothing live"):format(id, tab), function()
        local spy = I.Spy()
        local w = page[3]()
        local ns, WPv, WS = w.ns, w.ns.WorkspacePreview, w.ns.Workspace
        if w.close then w:close() else WS.Close() end
        if page[4] then page[4](w) end
        WS.Open("windows")
        restyle(w, 1)
        WS.Close()
        for _ = 1, 4 do stub.RunTimers() end
        local listening = watchers(ns)

        local wrong, draws, before = {}, 0, nil
        local every = 4 -- a draw in so many is walked round, the first among them
        local function note(line) wrong[line] = true end

        -- A draw begins at FitBegin and ends at FitScale.

        local begin, scale = WPv.FitBegin, WPv.FitScale
        WPv.FitBegin = function(...)
            begin(...)
            before = draws % every == 0 and I.Snapshot({ [WS.Window().p.frame] = true }) or nil
            draws = draws + 1
            spy.on = true
        end
        WPv.FitScale = function(...)
            spy.on = false
            for _, line in ipairs(before and I.Changed(before) or {}) do
                if not kept(line) then note("changed by a draw: " .. line:gsub(": .*", "")) end
            end
            before = nil
            return scale(...)
        end
        w:open(id, tab)
        local world = WS.Window().specimen
        restyle(w, 2)
        restyle(w, 3)
        WPv.FitBegin, WPv.FitScale = begin, scale
        for name, from in pairs(spy.from) do if not OWN[name] then note("live call: " .. name .. " from " .. from) end end
        T.truthy(draws >= 4, "it drew: " .. draws)
        for path in pairs(I.Holding({ [world] = true })) do
            if not keyed(path) then note("held: " .. path) end
        end

        -- With Settings closed the same changes pass the preview by.

        WS.Close()
        for _ = 1, 4 do stub.RunTimers() end
        if watchers(ns) ~= listening then note(("mover watches left: %d, %d before"):format(watchers(ns), listening)) end
        local was = drawn(world)
        restyle(w, 4)
        for _, line in ipairs(moved(was, drawn(world))) do note("changed while closed: " .. line) end
        local list = {}
        for line in pairs(wrong) do list[#list + 1] = line end
        table.sort(list)
        T.eq(table.concat(list, "\n"), "", "nothing live is touched")
        T.eq(#stub.errors, 0, tostring(stub.errors[1]))
    end)
end

-- The Player and Target worlds: a rogue with combo points, unless o names another class.
function M.unit(o)
    return function() return U.load({ class = o and o.class or "ROGUE", combo = true }) end
end

-- The cast bar and the swing lanes in Daylight UI's bar animation style, with the cues that ask the client.
function M.animated(style)
    return function(w)
        for _, id in ipairs({ "player", "target" }) do w:key(id, "cast.motion", style) end
        w:key("player", "swing.look", "lanes")
        w:key("player", "swing.motion", style)
        w:key("player", "swing.stopCue", true)
        w:key("player", "swing.rangeText", true)
        w:key("player", "swing.showIcon", true)
    end
end
function M.group(o) return function() return G.load(o or {}) end end

return M
