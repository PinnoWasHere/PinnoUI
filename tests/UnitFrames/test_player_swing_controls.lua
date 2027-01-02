local stub = require("stub")

-- Every control on the Swing timer tab is live only where it changes what is drawn
-- (docs/tasks/p1-swing.yaml, corrections round two). For each look, arrangement and a hand on
-- its own: every live control changes the swing timer's drawn widgets when its value changes, in
-- one of a few scenes; every disabled one gives its reason.

-- Font families as plain tables, so a font's file shows in the drawn output.
local function families()
    _G.CreateFontFamily = function(name, members) return { name = name, members = members } end
end

local DUI
local function load(set)
    families()
    local ns
    DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = { name = "Pinno", class = "WARRIOR", isPlayer = true, health = 620, maxHealth = 1000,
            pct = 62, power = 50, maxPower = 100, powerType = 1, powerToken = "RAGE", guid = "Player-1-0000TEST",
            level = 60 } })
        stub.SetScreen(5120, 1440, 0.64)
        stub.swing.speeds = { 2.6, 1.8, 3.0 }
    end })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    for k, v in pairs(set) do ns.Player.Set(k, v) end
    return DUI, ns
end

local function swing(ns) return ns.Player.Production.swing end
local function fire(t, dur) stub.FireEvent("PLAYER_SWING", dur, Enum.PlayerSwingType[t]) end

-- == The drawn output ==

-- The fake game's state of a widget, without its links, scripts and bookkeeping.
local SKIP = { __parent = true, __scripts = true, __events = true, __unitEvents = true, __refreshes = true,
    __timer = true, __anims = true, __shownAnims = true, __playing = true, __mouse = true, __wheel = true,
    __propagate = true, __hooks = true, __name = true }

local function ser(v, ids, depth, out)
    local t = type(v)
    if t == "number" then
        out[#out + 1] = ("%.4f"):format(v)
    elseif t == "table" then
        if rawget(v, "__type") then
            out[#out + 1] = ids[v] and ("w" .. ids[v]) or ("ext:" .. tostring(rawget(v, "__name")))
        elseif depth > 3 then
            out[#out + 1] = "{...}"
        else
            local keys = {}
            for k in pairs(v) do if type(k) ~= "function" and type(v[k]) ~= "function" then keys[#keys + 1] = k end end
            table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
            out[#out + 1] = "{"
            for _, k in ipairs(keys) do
                out[#out + 1] = tostring(k) .. "="
                ser(v[k], ids, depth + 1, out)
                out[#out + 1] = ","
            end
            out[#out + 1] = "}"
        end
    elseif t ~= "function" and t ~= "userdata" then
        out[#out + 1] = tostring(v)
    end
end

-- Every widget under the swing timer's holder and the hands' pods, in order, as one string,
-- and the fade Daylight UI reads for them (mode, faded alpha, mouseover, delay, opacity, target).
local function snapshot(ns)
    local S = swing(ns)
    local roots = { S.holder }
    for _, key in ipairs({ "main", "off", "ranged" }) do
        local pod = S.lanes[key] and S.lanes[key].pod
        if pod then roots[#roots + 1] = pod end
    end
    local list, ids = {}, {}
    local function walk(w)
        if ids[w] then return end
        list[#list + 1] = w
        ids[w] = #list
        for _, r in ipairs({ w:GetRegions() }) do walk(r) end
        for _, c in ipairs({ w:GetChildren() }) do walk(c) end
    end
    for _, r in ipairs(roots) do walk(r) end
    local out = {}
    for i, w in ipairs(list) do
        out[#out + 1] = "\n" .. i .. ":" .. tostring(w.__type)
        if not w:IsVisible() then
            out[#out + 1] = " hidden"
            goto next
        end
        local keys = {}
        for k in pairs(w) do
            if type(k) == "string" and k:sub(1, 2) == "__" and not SKIP[k] then keys[#keys + 1] = k end
        end
        table.sort(keys)
        for _, k in ipairs(keys) do
            out[#out + 1] = " " .. k .. "="
            ser(w[k], ids, 0, out)
        end
        ::next::
    end
    local fade = { DUI.Fade.Read({ scope = "PenUltimateUI", path = "instances." .. ns.Player.KEY .. ".swingFade" }) }

    -- A fade that never fades applies its opacity only.

    if fade[1] == "never" then fade = { fade[1], fade[5] } end
    out[#out + 1] = "\nfade:"
    ser(fade, ids, 0, out)
    return table.concat(out)
end

-- == Scenes ==

-- Runs the Unfolding Reveal to its end.
local function settle(ns)
    local r = swing(ns).revealer
    for _ = 1, 20 do if r.__scripts.OnUpdate then stub.RunOnUpdate(r, 0.1) end end
end

-- Every swing lands and its grace ends.
local function land(ns)
    for _ = 1, 6 do
        stub.Advance(2)
        for _, key in ipairs({ "main", "off", "ranged" }) do
            local d = swing(ns).lanes[key].driver
            if d.__scripts.OnUpdate then stub.RunOnUpdate(d, 0.5) end
        end
    end
    settle(ns)
end

local function run(ns)
    fire("MainHand", 2.6)
    fire("OffHand", 1.8)
    fire("Ranged", 3.0)
    settle(ns)
end

local function queue(name)
    stub.swing.current[name] = true
    stub.FireEvent("ACTIONBAR_UPDATE_STATE")
end

local function unqueue(name)
    stub.swing.current[name] = nil
    stub.FireEvent("ACTIONBAR_UPDATE_STATE")
end

-- Each scene: set up, then put back. A control is tried in each until one shows its effect.
local SCENES = {
    { "swinging", function(ns) run(ns) end, function() end },
    { "idle", function(ns) land(ns) end, function(ns) run(ns) end },
    { "queued", function() queue("Heroic Strike") end, function() unqueue("Heroic Strike") end },
    { "cleave", function() queue("Cleave") end, function() unqueue("Cleave") end },
    { "sample", function(ns) swing(ns).Sample(true) end, function(ns) swing(ns).Sample(false); run(ns) end },
    { "opening", function(ns) land(ns); fire("OffHand", 1.8) end, function(ns) run(ns) end },
    { "one weapon", function(ns) ns.Player.Set("swing.off", false); settle(ns) end,
        function(ns) ns.Player.Reset("swing.off"); settle(ns) end },
}

-- == The tab ==

local function controls(ns)
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(6)
    win = ns.Workspace.Window()
    local out = {}
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if type(c) == "table" and c.o and c.o.reset and c.o.set then
                local label = (c.label and T.label(c)) or (c.text and c.text:GetText()) or "?"
                out[#out + 1] = { c = c, label = label }
            end
        end
    end
    return out
end

-- The values a control can move to from v.
local function others(c, v)
    local o, out = c.o, {}
    if c.kind == "check" then
        out[1] = not v
    elseif c.kind == "dropdown" then
        for _, ch in ipairs(o.choices()) do if ch[1] ~= v then out[#out + 1] = ch[1] end end
    elseif c.kind == "swatch" then
        out[1] = { 0.1, 0.8, 0.3 }
        out[2] = { 0.9, 0.2, 0.6 }
    else
        for _, x in ipairs({ o.max, o.min, (o.min + o.max) / 2 }) do
            if math.abs(x - (v or 0)) > 1e-9 then out[#out + 1] = x end
        end
    end
    return out
end

local function copy(t)
    if type(t) ~= "table" then return t end
    local o = {}
    for k, v in pairs(t) do o[k] = copy(v) end
    return o
end

-- Moves the control to each other value in turn (the first limit of them) and back; true at the
-- first that changes the drawn output, at once or, when the reveal was at rest, once it settles.
local function acts(ns, c, before, limit)
    local r = swing(ns).revealer
    local resting = r.__scripts.OnUpdate == nil
    local store = ns.Layout.Store("player")
    local v = copy(c.o.get())
    local raw = {}
    for k, x in pairs(store) do raw[k] = copy(x) end
    local changed = false
    for i, x in ipairs(others(c, v)) do
        if limit and i > limit then break end
        c.o.set(x)
        changed = snapshot(ns) ~= before
        if not changed and resting then
            settle(ns)
            changed = snapshot(ns) ~= before
        end

        -- Back as it was: a key it stored is reset, a key stored before takes its old value.

        local stored = false
        for k in pairs(store) do if raw[k] == nil then stored = true end end
        if stored then c.o.reset.run() else c.o.set(v) end
        if resting then settle(ns) end
        if changed then break end
    end
    return changed
end

local STATES = {
    { "joined, attached", { ["swing.look"] = "joined" } },
    { "joined, detached", { ["swing.look"] = "joined", ["swing.attach"] = false } },
    { "lanes, attached", { ["swing.look"] = "lanes" } },
    { "lanes, detached", { ["swing.look"] = "lanes", ["swing.attach"] = false } },
    { "joined, main hand on its own", { ["swing.look"] = "joined", ["swingMain.detach"] = true } },
    { "lanes, main hand on its own", { ["swing.look"] = "lanes", ["swingMain.detach"] = true } },
}

for _, state in ipairs(STATES) do
    T.test("swing controls: " .. state[1] .. ": each live control changes the drawing, each disabled one says why", function()
        local _, ns = load(state[2])
        run(ns)
        local list = controls(ns)
        T.truthy(#list > 80, "the tab's controls")
        local first = snapshot(ns)
        T.eq(snapshot(ns), first, "the drawing reads the same twice")
        local bad = {}
        for _, e in ipairs(list) do
            local c = e.c
            if c.o.hidden and c.o.hidden() then
                -- Not on the page in this state.
            elseif c.o.disabled and c.o.disabled() then
                local why = c.o.reason and c.o.reason()
                if not (type(why) == "string" and #why > 10) then bad[#bad + 1] = e.label .. " (off, no reason)" end
                if acts(ns, c, snapshot(ns), 1) then bad[#bad + 1] = e.label .. " (off, yet it changes the drawing)" end
            else
                local ok = false
                for _, scene in ipairs(SCENES) do
                    scene[2](ns)
                    ok = acts(ns, c, snapshot(ns))
                    scene[3](ns)
                    if ok then break end
                end
                if not ok then bad[#bad + 1] = e.label .. " (live, no effect)" end
            end
        end
        T.eq(#bad, 0, state[1] .. ": " .. table.concat(bad, "; "))
        ns.Workspace.Close()
    end)
end
