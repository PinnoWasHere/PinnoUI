local stub = require("stub")

-- The world of the Party, Raid and Portraits preview tests (test_p3_preview_groups*.lua): the plugin
-- loaded with one live player, the Settings window's sections and preview tiles, and pictures of
-- what a frame draws.

local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = { name = "Livename", class = "DRUID", isPlayer = true, health = 100, maxHealth = 1000,
            pct = 10, mana = 5, maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 12 } })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    for _, m in ipairs(o.on or {}) do ns.mod.db[m].enabled = true end
    return DUI, ns
end

local function plain(v)
    if type(v) ~= "table" then return v end
    local c = {}
    for k, x in next, v do c[k] = plain(x) end
    return c
end

-- The paths where a and b differ, but the Settings window's own saved view.
local function diff(a, b, at, out)
    out, at = out or {}, at or ""
    if type(a) ~= "table" or type(b) ~= "table" then
        if a ~= b then out[#out + 1] = at end
        return out
    end
    local keys = {}
    for k in next, a do keys[k] = true end
    for k in next, b do keys[k] = true end
    for k in pairs(keys) do
        if k ~= "workspace" then diff(a[k], b[k], at .. "." .. tostring(k), out) end
    end
    return out
end

local function section(ns, name)
    for _, b in ipairs(T.sections(ns.Workspace.Window())) do
        if b.text:GetText() == name then b:GetScript("OnClick")(b) end
    end
end

local function open(ns, page, name)
    ns.Workspace.Open(page)
    if name then section(ns, name) end
end

local function group(ns) return ns.Workspace.PreviewOf().group end
local function band(ns) return ns.Workspace.Window().inputs end
local function click(b) b:GetScript("OnClick")(b) end
local function percent(tile) return stub.Text(tile.Frame().text.percent) end

-- The shown tiles from the top (then the left) down, by fixture name.
local function names(g)
    local list = {}
    for fx, tile in pairs(g.tiles) do
        if tile.Running() and tile.Frame().frame:IsShown() then list[#list + 1] = { fx.UnitName, tile } end
    end
    table.sort(list, function(a, b)
        local _, _, _, ax, ay = a[2].Frame().frame:GetPoint(1)
        local _, _, _, bx, by = b[2].Frame().frame:GetPoint(1)
        if math.abs(ax - bx) > 1 then return ax < bx end
        return ay > by
    end)
    local out = {}
    for i, e in ipairs(list) do out[i] = e[1] end
    return table.concat(out, " ")
end

local function tileOf(g, name)
    for fx, tile in pairs(g.tiles) do if fx.UnitName == name then return tile end end
end

-- Everything the shown parts of a frame hold in the fake game, as lines: the plain values each
-- frame and region was given (its places, size, color, art, text, value), two tables deep.
local function picture(root)
    local out = {}
    local function values(t, depth)
        local list = {}
        for k, v in next, t do
            local kind = type(v)
            if kind == "number" then
                list[#list + 1] = tostring(k) .. "=" .. ("%.3f"):format(v)
            elseif kind == "string" or kind == "boolean" then
                list[#list + 1] = tostring(k) .. "=" .. tostring(v)
            elseif kind == "table" and depth > 0 and not rawget(v, "__type") and type(k) ~= "table" then
                list[#list + 1] = tostring(k) .. "={" .. values(v, depth - 1) .. "}"
            end
        end
        table.sort(list)
        return table.concat(list, ",")
    end
    local function own(r)
        local t = {}
        for k, v in next, r do
            if type(k) == "string" and k:sub(1, 2) == "__" and k ~= "__children" and k ~= "__regions" and k ~= "__parent" then t[k] = v end
        end
        return values(t, 2)
    end
    local function walk(f, path)
        if not f:IsShown() then return end
        out[#out + 1] = path .. ": " .. own(f)
        for i, r in ipairs({ f:GetRegions() }) do
            if r:IsShown() then out[#out + 1] = path .. "/" .. i .. ": " .. own(r) end
        end
        for i, c in ipairs({ f:GetChildren() }) do walk(c, path .. ">" .. i) end
    end
    walk(root, "")
    return out
end

local function firstDiff(a, b)
    for i = 1, math.max(#a, #b) do
        if a[i] ~= b[i] then return ("line %d: %s | %s"):format(i, tostring(a[i]), tostring(b[i])) end
    end
end

-- Gives the aura icons the look setting key belongs to, so it has something to draw.
local function wear(key, set)
    local look = key:find("^auraPaper") and "paper" or key:find("^aura%u") and not key:find("^auraLook") and "quiet"
    if look then set("auraLook.style", look) end
end

-- Gives the members waiting for a held slider's value their turns.
local function turns(g)
    for _ = 1, 40 do
        local step = g.host:GetScript("OnUpdate")
        if not step then return end
        step(g.host, 1 / 60)
    end
end

-- Daylight UI's rows that let your own heals and heal absorbs draw.
local function healRows(DUI)
    DUI:Set("UnitFrames", "colors.ownHealPaint", "custom")
    DUI:Set("UnitFrames", "colors.healAbsorbs", true)
end

-- Every slider key of the page, set to a value inside its range the way a held slider draws it
-- (its key alone, Workspace.HeldKey), then drawn in full: both pictures are the same.
local function heldAsFull(ns, settings, set, get, still)
    local g = group(ns)
    local keys = {}
    for key, spec in pairs(settings) do if type(spec) == "table" and spec.lo then keys[#keys + 1] = key end end
    table.sort(keys)
    local held
    local real = ns.Workspace.HeldKey
    ns.Workspace.HeldKey = function() return held end

    -- One scale throughout, so a size that no longer fits changes nothing else.
    ns.WorkspacePreview.FitScale = function() return 1, false end
    local bad, moved = {}, 0
    for _, key in ipairs(keys) do
        wear(key, set)
        local spec, was = settings[key], get(key)
        local v = spec.lo + (spec.hi - spec.lo) * 0.77
        if key:find("count$") then v = was == 3 and 2 or 3 end
        if key == "groups" then v = 1 end
        ns.Workspace.Preview()
        local before = picture(g.host)
        set(key, v)
        held = key
        ns.Workspace.Preview()
        held = nil
        turns(g)
        local a = picture(g.host)
        ns.Workspace.Preview()
        local b = picture(g.host)
        if firstDiff(before, a) then
            moved, still[key] = moved + 1, false
        elseif still[key] == nil then
            still[key] = true
        end
        local d = firstDiff(a, b)
        if d then bad[#bad + 1] = key .. ": " .. d end
        set(key, was)
    end
    ns.Workspace.HeldKey = real
    return bad, moved, #keys
end

-- The keys that moved no picture.
local function unmoved(still)
    local out = {}
    for key, v in pairs(still) do if v then out[#out + 1] = key end end
    table.sort(out)
    return table.concat(out, " ")
end

-- The Party's settings mine picks, held on each section: a held draw is a whole one's. Returns the keys that moved no picture.
local function heldParty(mine)
    local _, ns = load()
    ns.Party.Set("dispelTint.on", true)
    ns.Party.Set("percent.shadow", true)
    ns.Party.Set("cc.count", 1)

    -- The layers the look ships off, on, so the settings of each show.
    for key, v in pairs({ ["fill.grain"] = 0.1, ["bloom.alpha"] = 0.5, ["shadow.alpha"] = 0.5, ["plate.alpha"] = 1, ["percent.source"] = "classdark",
        ["rail.divider.size"] = 1, ["castBloom.alpha"] = 0.5, ["castShadow.alpha"] = 0.5, ["castGlow.alpha"] = 0.5,
        ["castFault.alpha"] = 1, ["castNormal.color1"] = { 1, 0, 0 }, ["castNormal.color3"] = { 0, 0, 1 } }) do
        T.truthy(ns.Party.Set(key, v) ~= false, key)
    end
    local still, settings = {}, {}
    for key, spec in pairs(ns.Party.SETTINGS) do if mine(key) then settings[key] = spec end end
    for _, name in ipairs({ "General", "States", "Cast" }) do
        open(ns, "party", name)
        local bad, moved, n = heldAsFull(ns, settings, ns.Party.Set, function(k) return ns.Party.Settings()[k] end,
            still)
        print(("  party %s: %d of %d keys move the picture"):format(name, moved, n))
        T.eq(table.concat(bad, "\n"), "", name)
    end
    return unmoved(still)
end

return { load = load, plain = plain, diff = diff, section = section, open = open, group = group,
    band = band, click = click, percent = percent, names = names, tileOf = tileOf, picture = picture,
    firstDiff = firstDiff, turns = turns, healRows = healRows, heldAsFull = heldAsFull, wear = wear,
    unmoved = unmoved, heldParty = heldParty }
