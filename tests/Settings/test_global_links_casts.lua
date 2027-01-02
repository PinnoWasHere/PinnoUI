local stub = require("stub")
local W = require("raid_world")

-- Every cast bar follows Global appearance > Cast bars (docs/tasks/global-links-casts.yaml; D13, D26):
-- each link of the Player's, Target's, Focus's and Party's bar against the defaults, a stored global
-- value and what the bar draws from it; the live bars; the pages' source tags, Follow global and Reset
-- section; the Cast bars tab and its preview; and a profile's look.

local SINGLE = { player = "Production", target = "Target", focus = "Focus" }
local IDS = { "player", "target", "focus", "party" }

local function unit(name, class, isPlayer)
    return { name = name, class = class, isPlayer = isPlayer, health = 64, maxHealth = 100, pct = 64, power = 30, maxPower = 100,
        powerType = 0, powerToken = "MANA", level = 60, reaction = 5, classification = "normal", guid = "Creature-0-" .. name }
end

local function load(o)
    o = o or {}
    local DUI, ns = W.Load({ party = o.party })
    stub.units.target, stub.units.focus = unit("Sapper", "WARRIOR", false), unit("Frost", "MAGE", true)
    for _, id in ipairs(o.on or {}) do
        ns.Daylight.SetOwn(id .. ".enabled", true)
        ns.Player[SINGLE[id]].Apply()
    end
    return DUI, ns
end

local function read(ns, id)
    if SINGLE[id] then return (ns.Player[SINGLE[id]].Settings()) end
    return ns.Party.Settings()
end

local function put(ns, id, k, v)
    if SINGLE[id] then return ns.Player[SINGLE[id]].Set(k, v) end
    return ns.Party.Set(k, v)
end

local function own(ns, id)
    if SINGLE[id] then return (ns.Player[SINGLE[id]].Store()) end
    return ns.Party.Own()
end

local function text(v)
    if type(v) == "table" then
        local keys, out = {}, {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        for i, k in ipairs(keys) do out[i] = tostring(k) .. "=" .. text(v[k]) end
        return "{" .. table.concat(out, " ") .. "}"
    end
    return type(v) == "number" and ("%.4f"):format(v) or tostring(v)
end

local function setGlobal(ns, g, v)
    T.truthy(ns.Links.SetGlobal(g, v), g)
    ns.Links.Changed(g)
end

local function eachGlobal(ns, fn)
    for g, def in pairs(ns.Links.GLOBAL) do
        if g:find("^cast%.") then fn(g, def) end
    end
end

-- A value of global key g that is no bar's default, one of its own for each key.
local function offDefault(ns)
    local names, out = {}, {}
    eachGlobal(ns, function(g) names[#names + 1] = g end)
    table.sort(names)
    for i, g in ipairs(names) do
        local spec = ns.Links.GLOBAL[g].spec
        out[g] = spec == "color" and { i / 100, 0.9, 1 - i / 100 } or spec.lo + (spec.hi - spec.lo) * (0.4 + i / 1000)
    end
    return out, names
end

local function clean() T.eq(table.concat(stub.errors, "\n"), "", "no Lua error") end

-- What store id's bar draws in state kind: the strip's values and its two texts' sizes and inks. The
-- party draws from the snapshot its tiles read.
local function drawn(ns, id, kind)
    local PT, R = ns.PlayerTiming, ns.Render
    local s = read(ns, id)
    if id == "party" then s = ns.Party.Look(s) end
    local look = PT.IvoryState(s, kind)
    local out = { strip = PT.IvoryValues(s, look, 200, 20, 1, false, true) }
    local was = R.TextColor
    R.TextColor = function(name, ink, alpha) out[name] = { ink = { ink[1], ink[2], ink[3] }, alpha = alpha, size = s[name .. ".size"] } end
    local ink = ns.Style.CAST.text.ink
    PT.TextColor("castSpell", s, "castSpell", {}, ink)
    if s["castTime.stateInk"] ~= false then R.TextColor("castTime", look.ink, s["castTime.alpha"]) else
        PT.TextColor("castTime", s, "castTime", {}, ink)
    end
    R.TextColor = was

    -- A channel's ticks are drawn beside the strip (PlayerTiming PlaceTicks).

    for _, field in ipairs({ "color", "alpha", "size" }) do out["tick " .. field] = s["castTicks." .. field] end

    -- Its shape and the sizes of its burst and shatter are each bar's own.

    out.strip.cut, out.strip.tail = nil, nil
    for _, part in pairs({ out.strip.comic.burst, out.strip.comic.shatter }) do part.size = nil end
    return out
end

local function drawnAll(ns, id)
    local out = {}
    for _, kind in ipairs(ns.PlayerTiming.STATES) do out[kind] = drawn(ns, id, kind) end
    return text(out)
end

-- == The table ==

T.test("cast links: the four cast bars link every cast setting on Global appearance, and no other frame has one", function()
    local _, ns = load()
    local shown = {}
    for _, sec in ipairs(ns.Links.GLOBAL_TABS.casts) do for _, g in ipairs(sec.keys) do shown[g] = (shown[g] or 0) + 1 end end
    for id in pairs(ns.Links.MAP) do
        local bar = SINGLE[id] or id == "party"
        local has = {}
        for k in pairs(ns.Links.MAP[id]) do
            local g = ns.Links.Of(id, k)
            has[g] = true
            T.truthy(ns.Links.GLOBAL[g], id .. " " .. k .. " links to a global setting")
        end
        eachGlobal(ns, function(g)
            T.eq(has[g] == true, bar and true or false, id .. " " .. g)
            T.eq(shown[g], 1, g .. " has one row")
        end)
    end
end)

T.test("cast links: with no global stored every bar resolves every cast setting as with no links, in both looks", function()
    local _, ns = load()
    for _, look in ipairs({ "ivory", "porcelain" }) do
        for id in pairs(SINGLE) do T.truthy(put(ns, id, "cast.look", look)) end
        local n = 0
        for _, id in ipairs(IDS) do
            local now = {}
            for k in pairs(ns.Links.MAP[id]) do now[k] = text(read(ns, id)[k]) end
            local map, kept = ns.Links.MAP[id], {}
            for k, e in pairs(map) do kept[k] = e end
            for k in pairs(kept) do map[k] = nil end
            for k, v in pairs(now) do
                T.eq(v, text(read(ns, id)[k]), look .. " " .. id .. " " .. k)
                n = n + 1
            end
            for k, e in pairs(kept) do map[k] = e end
        end
        T.truthy(n > 200, "every link looked at")
    end
end)

T.test("cast links: a link is calibrated exactly while the bar draws something else than the global default", function()
    local _, ns = load()
    local L = ns.Links
    for _, id in ipairs(IDS) do
        local before = text(drawn(ns, id, "normal"))
        for k in pairs(L.MAP[id]) do
            local g, cal, to = L.Of(id, k)
            if g:find("^cast%.") then
                local st = read(ns, id)
                T.eq(L.Calibrated(id, st, k), cal == true, id .. " " .. k .. ": in Ivory Pulse only a fixed one")
                local want = L.Default(g)
                if to then want = to(want) end

                -- A color and its source draw together, so what they draw is compared below.

                if not k:find("%.source$") and not k:find("Ink$") and not k:find("^castSpell%.custom") and not k:find("^castTime%.custom") then
                    T.eq(cal == true, text(st[k]) ~= text(want), id .. " " .. k)
                end
            end
        end
        eachGlobal(ns, function(g)
            setGlobal(ns, g, L.Default(g))
            T.eq(text(drawn(ns, id, "normal")), before, id .. " draws a cast the same with " .. g .. " at its default")
            setGlobal(ns, g, nil)
        end)
    end
    T.eq(L.Calibrated("party", read(ns, "party"), "castTime.custom"), true, "the party's time never took the cast's color")
end)

T.test("cast links: the Porcelain cast look keeps its own texts until Use global", function()
    local _, ns = load()
    local L = ns.Links
    T.truthy(put(ns, "player", "cast.look", "porcelain"))
    setGlobal(ns, "cast.spellSize", 20)
    setGlobal(ns, "cast.spellColor", { 0, 1, 0 })
    local st = read(ns, "player")
    T.eq(st["castSpell.size"], 0, "fitted to the bar")
    T.eq(st["castSpell.source"], "neutral")
    T.eq(L.Source("player", st, "castSpell.size"), "local")
    T.truthy(L.UseGlobal("player", st, "castSpell.size", ns.Player.Reset))
    T.eq(st["castSpell.size"], 20)
end)

-- == A stored global value ==

T.test("cast links: Follow global makes the four bars draw alike, each global value in them", function()
    local _, ns = load()
    local L = ns.Links
    local values, names = offDefault(ns)
    for _, id in ipairs(IDS) do

        -- Values of the bar's own that hide the global colors until it follows.

        put(ns, id, "castFill.source", "custom")
        put(ns, id, "castSpell.source", "class")
        put(ns, id, "castTime.stateInk", true)
        put(ns, id, "castRim.source", "state")
        local _, ok = L.FollowSection(id, own(ns, id), "cast", function(k) return put(ns, id, k, nil) end)
        T.truthy(ok, id)
        T.eq(id == "party" and "class" or read(ns, id)["castFill.source"], "class", id)
    end
    local was = {}
    for _, g in ipairs(names) do
        for _, id in ipairs(IDS) do was[id] = drawnAll(ns, id) end
        setGlobal(ns, g, values[g])
        for _, id in ipairs(IDS) do T.truthy(drawnAll(ns, id) ~= was[id], id .. " draws " .. g) end
    end
    for _, id in ipairs(IDS) do
        for _, kind in ipairs(ns.PlayerTiming.STATES) do
            T.eq(text(drawn(ns, id, kind)), text(drawn(ns, "player", kind)), id .. " " .. kind)
        end
    end
    clean()
end)

T.test("cast links: a bar's own value wins, 0 too; a calibrated one waits for Use global", function()
    local _, ns = load()
    local L = ns.Links
    put(ns, "target", "castFace.alpha", 0)
    setGlobal(ns, "cast.fillOpacity", 0.5)
    T.eq(read(ns, "target")["castFace.alpha"], 0)
    for _, id in ipairs({ "player", "focus", "party" }) do T.eq(read(ns, id)["castFace.alpha"], 0.5, id) end
    setGlobal(ns, "cast.fillOpacity", 0)
    T.eq(read(ns, "party")["castFace.alpha"], 0, "a global 0")

    local size = read(ns, "party")["castRim.size"]
    setGlobal(ns, "cast.rimSize", 4)
    T.eq(read(ns, "player")["castRim.size"], 4)
    T.eq(read(ns, "party")["castRim.size"], size, "the party's thinner rim stays")
    T.truthy(L.UseGlobal("party", own(ns, "party"), "castRim.size", function(k) return put(ns, "party", k, nil) end))
    T.eq(read(ns, "party")["castRim.size"], 4)
end)

T.test("cast links: a text size the party follows is one its own row can hold", function()
    local _, ns = load()
    local spec, REF = ns.Party.SETTINGS["castSpell.size"], ns.Player.REF
    local g = ns.Links.GLOBAL["cast.spellSize"].spec
    T.truthy(spec.lo <= g.lo * REF + 1e-9 and spec.hi >= g.hi * REF - 1e-9)
end)

T.test("cast links: a picked rim, bloom, glow, edge or text color shows in every state; unset, each shows the cast's", function()
    local _, ns = load()
    local L = ns.Links
    T.eq(text(L.Global("cast.bloomColor")), text(L.Global("cast.fillMiddle")))
    setGlobal(ns, "cast.fillMiddle", { 0.2, 0.4, 0.6 })
    T.eq(text(L.Global("cast.bloomColor")), text({ 0.2, 0.4, 0.6 }), "its swatch follows the cast's middle")
    local d = drawn(ns, "player", "normal")
    for g, c in pairs({ ["cast.rimColor"] = d.strip.border.color, ["cast.edgeColor"] = d.strip.accents.lead.edgeColor,
        ["cast.timeColor"] = d.castTime.ink, ["cast.spellColor"] = d.castSpell.ink }) do
        T.eq(text(L.Global(g)), text(c), g .. "'s swatch is the color drawn")
    end

    -- The rim ships as ink; its Rim color row gives it the cast's own color.

    put(ns, "player", "castRim.source", "state")
    T.eq(text(drawn(ns, "player", "normal").strip.border.color), text({ 0.2, 0.4, 0.6 }))
    T.eq(text(drawn(ns, "player", "channel").strip.border.color), text(ns.Style.CAST.states.channel[2]), "a channel keeps its own")
    put(ns, "player", "castRim.source", nil)
    local red = { 0.9, 0.1, 0.1 }
    for _, g in ipairs({ "cast.rimColor", "cast.bloomColor", "cast.glowColor", "cast.edgeColor", "cast.spellColor", "cast.timeColor" }) do
        setGlobal(ns, g, red)
    end
    for _, id in ipairs({ "player", "target", "focus" }) do
        for _, kind in ipairs(ns.PlayerTiming.STATES) do
            local d = drawn(ns, id, kind)
            for name, c in pairs({ rim = d.strip.border.color, bloom = d.strip.bloom.color, glow = d.strip.accents.lead.color,
                edge = d.strip.accents.lead.edgeColor, spell = d.castSpell.ink, time = d.castTime.ink }) do
                T.eq(text(c), text(red), id .. " " .. kind .. " " .. name)
            end
        end
    end
end)

T.test("cast links: a state's own rim shows over the shipped rim color, and a rim color the player picked comes first", function()
    local _, ns = load()
    local green, red, blue = { 0.1, 0.9, 0.1 }, { 0.9, 0.1, 0.1 }, { 0.1, 0.1, 0.9 }
    local function rim(id, kind) return text(drawn(ns, id, kind).strip.border.color) end
    local ink = text(ns.Style.CAST.border.color)
    for _, id in ipairs(IDS) do T.eq(rim(id, "interrupted"), ink, id .. " as it ships") end
    setGlobal(ns, "cast.interruptedRim", green)
    setGlobal(ns, "cast.protectedRim", blue)
    for _, id in ipairs(IDS) do
        T.eq(rim(id, "interrupted"), text(green), id)
        T.eq(rim(id, "protected"), text(blue), id)
        T.eq(rim(id, "normal"), ink, id .. ": the other states keep the rim color")
    end
    put(ns, "player", "castInterrupted.rim", red)
    T.eq(rim("player", "interrupted"), text(red), "its own")
    setGlobal(ns, "cast.rimColor", red)
    for _, id in ipairs(IDS) do T.eq(rim(id, "protected"), text(red), id .. ": one rim color in every state") end
end)

-- == The live bars ==

local function startCast(id)
    stub.units[id].cast = { name = "Frostbolt", texture = 135846, duration = stub.Duration(1.5), spellID = 116 }
    stub.FireEvent("UNIT_SPELLCAST_START", id, "Cast-" .. id, 116)
end

T.test("cast links: a global edit repaints every running cast bar at once, in a fight too", function()
    local _, ns = load({ on = { "player", "target", "focus" } })
    for id in pairs(SINGLE) do startCast(id) end
    local function strip(id) return ns.Player[SINGLE[id]].cast.bar.mat.last end
    for i, fight in ipairs({ false, true }) do
        if fight then stub.EnterCombat() end
        local c = { 0.1 * i, 0.5, 0.9 }
        setGlobal(ns, "cast.track", c)
        setGlobal(ns, "cast.rimColor", c)
        setGlobal(ns, "cast.trackOpacity", 0.2 * i)
        for id in pairs(SINGLE) do
            local what = id .. (fight and " in a fight" or "")
            T.eq(text(strip(id).well), text(c), what)
            T.eq(text(strip(id).border.color), text(c), what .. ", the rim")
            T.near(strip(id).wellAlpha, 0.2 * i, 1e-9, what)
        end
    end
    stub.LeaveCombat()
    clean()
end)

T.test("cast links: a color with its source draws each frame once", function()
    local _, ns = load({ on = { "player" }, party = true })
    local party, player = 0, 0
    local apply, redraw = ns.Party.Apply, ns.Player.Production.Redraw
    ns.Party.Apply = function() party = party + 1 end
    ns.Player.Production.Redraw = function(k) player = player + 1; return redraw(k) end
    setGlobal(ns, "cast.rimColor", { 1, 0, 0 })
    ns.Party.Apply, ns.Player.Production.Redraw = apply, redraw
    T.eq(party, 1, "the party")
    T.eq(player, 1, "the player")
end)

T.test("cast links: the party's live bars take a global edit at once and, in a fight, when it ends", function()
    local _, ns = load({ party = true })
    local tile = ns.Party.Tile(1)
    local u = tile.unit or "party1"
    stub.units[u].cast = { name = "Heal", texture = 1, duration = stub.Duration(2), spellID = 2050 }
    stub.FireEvent("UNIT_SPELLCAST_START", u, "Cast-p", 2050)
    local function well()
        for _, p in ipairs(tile.Parts()) do if p.cast then return text(p.cast.bar.mat.last.well) end end
    end
    setGlobal(ns, "cast.track", { 1, 0, 0 })
    T.eq(well(), text({ 1, 0, 0 }))
    stub.EnterCombat()
    setGlobal(ns, "cast.track", { 0, 1, 0 })
    T.eq(well(), text({ 1, 0, 0 }), "the party's own rule: it waits")
    stub.LeaveCombat()
    T.eq(well(), text({ 0, 1, 0 }))
    clean()
end)

-- == The pages ==

local function controls(win)
    local out = {}
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do if type(c) == "table" and c.o then out[#out + 1] = c end end
    end
    return out
end

local function tab(ns, module, id)
    ns.Workspace.Open(module)
    local win = ns.Workspace.Window()
    for i = 1, #T.sections(win) do
        ns.Workspace.SelectTab(i)
        if win.pageTab.id == id then return win end
    end
    error("no tab " .. id .. " on " .. module)
end

local function row(win, label)
    for _, c in ipairs(controls(win)) do if c.o.label == label then return c end end
    error("no row " .. label)
end

T.test("cast links: every linked setting of a cast page has a tagged row, for both texts, and Use global works on it", function()
    local _, ns = load()
    local WT = ns.WorkspacePlayerTiming
    local values = offDefault(ns)
    for g, v in pairs(values) do setGlobal(ns, g, v) end
    for _, p in ipairs({ { "player", WT, "castSpell" }, { "player", WT, "castTime" }, { "target", ns.WorkspacePlayer.Target.timing, "castTime" },
        { "focus" }, { "party" } }) do
        local id, seen, n = p[1], {}, 0
        local win = tab(ns, id, "cast")
        if p[2] then p[2].SelectCastText(p[3]) end
        ns.Workspace.Refresh()
        for _, c in ipairs(controls(win)) do
            if c.o.source then
                n = n + 1
                local s = c.o.source.state()
                T.truthy(s == "global" or s == "local", id .. " " .. tostring(c.o.label))
                seen[c.o.label] = s
            end
        end
        local want = 0
        for k in pairs(ns.Links.MAP[id]) do
            local other = p[3] == "castTime" and "^castSpell%." or "^castTime%."
            if k:find("^cast") and (id == "party" or not k:find(other) or k == "castTime.stateInk") then want = want + 1 end
        end
        T.eq(n, want, id .. ": a tag for each link")
        ns.Workspace.Close()
    end

    local win = tab(ns, "player", "cast")
    WT.SelectCastText("castTime")
    put(ns, "player", "castTime.size", 9)
    ns.Workspace.Refresh()
    local size = row(win, "Size")
    T.eq(size.o.source.state(), "local")
    size.src.frame:GetScript("OnClick")(size.src.frame)
    T.eq(size.o.source.state(), "global")
    T.eq(read(ns, "player")["castTime.size"], values["cast.timeSize"])
    WT.SelectCastText("castSpell")
    ns.Workspace.Close()
    clean()
end)

T.test("cast links: the Cast bar page's actions leave the health and power settings, and the reverse", function()
    local _, ns = load()
    local P = ns.Player
    for _, k in ipairs({ "bloom.alpha", "power.alpha", "castFace.alpha" }) do T.truthy(P.Set(k, 0.3), k) end
    local function press(b) b.hit:GetScript("OnClick")(b.hit) end
    local win = tab(ns, "player", "cast")
    press(win.actions.follow)
    T.isnil(rawget(P.Settings(), "castFace.alpha"))
    T.eq(P.Settings()["bloom.alpha"], 0.3)
    P.Set("castFace.alpha", 0.4)
    win = tab(ns, "player", "appearance")
    press(win.actions.reset)
    T.isnil(rawget(P.Settings(), "bloom.alpha"))
    T.isnil(rawget(P.Settings(), "power.alpha"))
    T.eq(P.Settings()["castFace.alpha"], 0.4)
    ns.Workspace.Close()
end)

-- == A color and its source ==

-- Each color with a source: its module keys' name, its global key, its row, and where drawn() has it.
local PAIRS = {
    { k = "castRim", g = "cast.rimColor", row = "Custom rim color", at = function(d) return d.strip.border.color end },
    { k = "castBloom", g = "cast.bloomColor", row = "Custom bloom color", at = function(d) return d.strip.bloom.color end },
    { k = "castGlow", g = "cast.glowColor", row = "Custom glow color", at = function(d) return d.strip.accents.lead.color end },
    { k = "castEdge", g = "cast.edgeColor", row = "Custom edge color", at = function(d) return d.strip.accents.lead.edgeColor end },
    { k = "castSpell", g = "cast.spellColor", text = true, at = function(d) return d.castSpell.ink end },
    { k = "castTime", g = "cast.timeColor", text = true, at = function(d) return d.castTime.ink end },
}
local RED, BLUE, GREEN = { 0.9, 0.1, 0.1 }, { 0.1, 0.2, 0.9 }, { 0.1, 0.8, 0.2 }

-- Calls fn(id, pair) for every pair of every bar; the party's texts have no source.
local function eachPair(fn)
    for _, id in ipairs(IDS) do
        for _, p in ipairs(PAIRS) do
            if not (id == "party" and p.text) then fn(id, p) end
        end
    end
end

local function saved(ns, id, k)
    local s = ns.Layout.Peek(id)
    if s then return rawget(s, k) end
end

-- The swatch of pair p on store id's open cast page.
local function swatch(ns, win, id, p)
    if p.text then
        ns.Controls.Set(row(win, "Text"), p.k)
        return row(win, "Custom text color")
    end
    if id ~= "party" then return row(win, p.row) end
    for _, c in ipairs(controls(win)) do if c.o.key == p.k .. ".custom" then return c end end
end

local function pairWorlds(fn)
    for _, live in ipairs({ true, false }) do
        local _, ns = load({ on = live and { "player", "target", "focus" } or {}, party = live })

        -- A layer at opacity 0 has no color row.

        for _, id in ipairs(IDS) do
            for _, k in ipairs({ "castBloom", "castGlow", "castEdge" }) do put(ns, id, k .. ".alpha", 0.5) end
        end
        fn(ns, live and "live" or "not running")
        clean()
    end
end

T.test("cast links: a color picked while its source follows the global stays when the global is reset", function()
    pairWorlds(function(ns, world)
        local picker = stub.ColorPicker()
        eachPair(function(id, p)
            local what = world .. " " .. id .. " " .. p.k
            local source, custom = p.k .. ".source", p.k .. ".custom"
            local function shown(kind) return text(p.at(drawn(ns, id, kind or "normal"))) end
            local ships = read(ns, id)[source]
            setGlobal(ns, p.g, RED)
            T.eq(shown(), text(RED), what .. " follows")
            local c = swatch(ns, tab(ns, id, "cast"), id, p)

            c.hit:GetScript("OnClick")(c.hit)
            picker:Move(BLUE[1], BLUE[2], BLUE[3])
            T.eq(shown(), text(BLUE), what .. " picking")
            picker:Cancel()
            T.isnil(saved(ns, id, custom), what .. " canceled")
            T.isnil(saved(ns, id, source), what .. " canceled, its source")
            T.eq(shown(), text(RED), what .. " canceled, drawn")

            c.hit:GetScript("OnClick")(c.hit)
            picker:Move(GREEN[1], GREEN[2], GREEN[3])
            picker:Move(BLUE[1], BLUE[2], BLUE[3])
            picker:Okay()
            T.eq(text(saved(ns, id, custom)), text(BLUE), what .. " stored")

            -- A source that ships as custom shows the color without being stored.

            T.eq(saved(ns, id, source) or ships == "custom" and ships, "custom", what .. " its source stored")
            for _, v in ipairs({ GREEN, false }) do
                setGlobal(ns, p.g, v or nil)
                for _, kind in ipairs({ "normal", "channel" }) do T.eq(shown(kind), text(BLUE), what .. " after a global edit") end
                T.eq(ns.Links.Source(id, read(ns, id), custom), "local", what)
            end
            ns.Workspace.Refresh()
            T.falsy(c.o.disabled and c.o.disabled(), what .. " its swatch still works")

            setGlobal(ns, p.g, RED)
            c.o.source.use()
            T.isnil(saved(ns, id, custom), what .. " Use global")
            T.isnil(saved(ns, id, source), what .. " Use global clears the source too")
            T.eq(shown(), text(RED), what .. " follows again")
            setGlobal(ns, p.g, nil)
            ns.Workspace.Close()
        end)
    end)
end)

-- A source that ships as custom (the rim's and the edge's ink) shows a color stored beside it.
T.test("cast links: a source left on its default with a color still stored does not follow, until Use global", function()
    pairWorlds(function(ns, world)
        eachPair(function(id, p)
            local what = world .. " " .. id .. " " .. p.k
            local source, custom = p.k .. ".source", p.k .. ".custom"
            local function shown() return text(p.at(drawn(ns, id, "channel"))) end
            local function tag(k) return ns.Links.Source(id, read(ns, id), k) end
            local before = shown()
            local kept = read(ns, id)[source] == "custom" and text(BLUE) or before
            put(ns, id, source, "custom")
            put(ns, id, custom, BLUE)
            put(ns, id, source, nil)
            T.eq(shown(), kept, what)
            setGlobal(ns, p.g, RED)
            T.eq(shown(), kept, what .. " with a global color")
            T.eq(tag(source), "local", what .. " its source's tag")
            T.eq(tag(custom), "local", what .. " its color's tag")
            T.eq(text(saved(ns, id, custom)), text(BLUE), what .. " kept")
            T.truthy(ns.Links.UseGlobal(id, own(ns, id), source, function(k) return put(ns, id, k, nil) end), what)
            T.eq(shown(), text(RED), what .. " Use global")
            T.eq(tag(source) .. tag(custom), "globalglobal", what)
            setGlobal(ns, p.g, nil)
            T.eq(shown(), before, what .. " as before")
        end)
    end)
end)

T.test("cast links: a source of the bar's own hides the global color, and both rows say Local", function()
    local _, ns = load()
    eachPair(function(id, p)
        local what = id .. " " .. p.k
        local first = p.text and "class" or "state"
        put(ns, id, p.k .. ".source", first)
        setGlobal(ns, p.g, RED)
        T.truthy(text(p.at(drawn(ns, id, "normal"))) ~= text(RED), what)
        T.eq(ns.Links.Source(id, read(ns, id), p.k .. ".custom"), "local", what)
        T.truthy(ns.Links.UseGlobal(id, own(ns, id), p.k .. ".custom", function(k) return put(ns, id, k, nil) end))
        T.eq(text(p.at(drawn(ns, id, "normal"))), text(RED), what .. " Use global on the color")
    end)
    put(ns, "player", "castTime.stateInk", true)
    T.eq(ns.Links.Source("player", read(ns, "player"), "castTime.custom"), "local", "the state's ink hides it too")
end)

T.test("cast links: a color and its source are in the same section, so its actions clear both", function()
    local _, ns = load()
    eachPair(function(id, p)
        local has = {}
        for _, k in ipairs(ns.Links.SECTIONS[id].cast) do has[k] = true end
        T.truthy(has[p.k .. ".source"] and has[p.k .. ".custom"], id .. " " .. p.k)
        for _, act in ipairs({ "FollowSection", "ResetSection" }) do
            put(ns, id, p.k .. ".source", "custom")
            put(ns, id, p.k .. ".custom", BLUE)
            ns.Links[act](id, own(ns, id), "cast", function(k) return put(ns, id, k, nil) end)
            T.isnil(saved(ns, id, p.k .. ".source"), act)
            T.isnil(saved(ns, id, p.k .. ".custom"), act)
        end
    end)
end)

-- == The Cast bars tab ==

T.test("cast links: the Cast bars tab stores, resets and is found by the search; opening it stores nothing", function()
    local _, ns = load()
    local win = tab(ns, "general", "casts")
    T.isnil((ns.mod.db.instances or {}).general, "nothing stored")
    T.eq(#controls(win), #(select(2, offDefault(ns))), "a row for each global")
    ns.Controls.Set(row(win, "Cast track opacity"), 40)
    T.eq(rawget(ns.mod.db.instances.general, "cast.trackOpacity"), 0.4)
    T.eq(read(ns, "party")["castWell.alpha"], 0.4)
    ns.Links.SetGlobal("unit.bloom", 0.3)
    local reset = win.actions.reset
    T.truthy(reset.frame:IsShown() and not win.actions.follow.frame:IsShown())
    reset.hit:GetScript("OnClick")(reset.hit)
    T.isnil(rawget(ns.mod.db.instances.general, "cast.trackOpacity"))
    T.eq(rawget(ns.mod.db.instances.general, "unit.bloom"), 0.3, "the Unit frames tab's stays")
    ns.Workspace.Close()
    clean()
end)

-- == The preview ==

T.test("cast links: the Cast bars preview draws one bar in each state, from the global values, as the player's bar would", function()
    local _, ns = load({ on = { "player" } })
    local PT, CP = ns.PlayerTiming, ns.WorkspaceCastPreview
    put(ns, "player", "castShape.cut", 9)
    local function check(what)
        for _, kind in ipairs(PT.STATES) do
            local b = CP.Bar(kind).bar
            T.truthy(CP.Bar(kind).holder:IsShown() and b.frame:IsShown(), kind .. " shows")
            local m = b.mat.last
            local s = ns.Layout.Fill({}, ns.Player.DEFAULTS, ns.Player.FOLLOW)
            local running = kind ~= "interrupted" and kind ~= "completed"
            local want = PT.IvoryValues(s, PT.IvoryState(s, kind), m.w, m.h, m.scale, false, running, false)
            T.eq(text(m.stops), text(want.stops), what .. " " .. kind)
            for _, k in ipairs({ "border", "bloom", "shadow", "well", "wellAlpha", "alpha", "accents", "cut" }) do
                T.eq(text(m[k]), text(want[k]), what .. " " .. kind .. " " .. k)
            end
        end
    end
    tab(ns, "general", "casts")
    check("defaults")
    for g, v in pairs((offDefault(ns))) do ns.Links.SetGlobal(g, v) end
    ns.Workspace.Layout()
    check("global values")
    T.eq(CP.Bar("normal").bar.mat.last.cut, ns.Style.CAST.cut, "never the player's own values")
    ns.Workspace.Close()
    clean()
end)

T.test("cast links: a global color changed on the tab shows in its preview, and later in the Player's and Unit frames'", function()
    local _, ns = load()
    local WP = ns.WorkspacePlayer
    tab(ns, "player", "cast")
    tab(ns, "general", "units")
    local win = tab(ns, "general", "casts")
    local green = { 0, 1, 0 }
    row(win, "Cast track color").o.set(green)
    T.eq(text(ns.WorkspaceCastPreview.Bar("channel").bar.mat.last.well), text(green))
    tab(ns, "general", "units")
    T.eq(text(ns.WorkspacePreview.Sample().cast.bar.mat.last.well), text(green), "Unit frames")
    tab(ns, "player", "cast")
    T.eq(text(WP.Preview().cast.bar.mat.last.well), text(green), "the Player's page")
    ns.Workspace.Close()
    clean()
end)

-- == Profiles ==

T.test("cast links: a profile's look brings the global cast colors, the time's too, and keeps the sizes", function()
    local PW = require("profiles_world")
    local DUI, ns = PW.fresh()
    ns.Profiles.Copy(PW.id(ns, "Default"), "Look")
    local settings = select(2, PW.id(ns, "Look")).settings
    local red = { 0.9, 0.1, 0.1 }
    settings.instances.general = settings.instances.general or {}
    settings.instances.general["cast.timeColor"], settings.instances.general["cast.track"] = red, red
    settings.instances.general["cast.timeSize"] = 30
    settings.instances.focus = { globalFollow = { ["castTime.size"] = true } }
    DUI, ns = PW.use(DUI, ns, "Look")
    for _, id in ipairs({ "player", "target", "focus" }) do
        T.eq(text(drawn(ns, id, "channel").castTime.ink), text(red), id .. " the time's color")
        T.eq(text(read(ns, id)["castWell.color"]), text(red), id)
        T.truthy(read(ns, id)["castTime.size"] < 15, id .. " its size stays")
    end
    T.eq(text(read(ns, "party")["castWell.color"]), text(red), "party")
    clean()
end)
