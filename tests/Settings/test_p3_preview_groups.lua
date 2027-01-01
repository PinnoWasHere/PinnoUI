local stub = require("stub")

-- The Party, Raid and Portraits pages' Settings previews (docs/tasks/p3-preview-groups.yaml; D15:
-- every module has a preview, live while a slider moves). The tiles are the frames' own on
-- fixtures: no events, no secure frame, no read of a live member, no store write.

local GW = require("group_preview_world")
local load, plain, diff, section, open, group = GW.load, GW.plain, GW.diff, GW.section, GW.open, GW.group
local band, click, percent, names, tileOf, picture = GW.band, GW.click, GW.percent, GW.names, GW.tileOf, GW.picture
local firstDiff, turns, healRows = GW.firstDiff, GW.turns, GW.healRows

-- The sections under Daylight UI's own sample, which loads its own art.
local THEIRS = { Pets = true, Targets = true }

T.test("groups: Party, Raid and Portraits draw a preview on every section, dimmed while off", function()
    local _, ns = load()
    ns.Daylight.SetOwn("portraits.enabled", false)      -- the portraits ship on
    for _, m in ipairs({ "party", "raid", "portraits" }) do
        open(ns, m)
        local win = ns.Workspace.Window()
        for _, b in ipairs(T.sections(win)) do
            click(b)
            local at = m .. " / " .. b.text:GetText()
            local kids = 0
            for _, c in ipairs({ win.specimen:GetChildren() }) do if c:IsShown() then kids = kids + 1 end end
            T.truthy(kids > 0, at .. ": something in the world")
            T.eq(win.specimen:GetAlpha(), ns.Workspace.OFF.alpha, at .. ": dimmed")
        end
        ns.Workspace.Close()
    end
end)

T.test("groups: the party follows Show yourself and the sort", function()
    local _, ns = load()
    open(ns, "party")
    local g = group(ns)
    T.eq(names(g), "Ironfell Dawnguard Quickblade Briscol", "by role")
    ns.Party.Set("sortBy", "index")
    ns.Workspace.Refresh()
    T.eq(names(g), "Quickblade Dawnguard Ironfell Briscol", "by roster order")
    ns.Party.Set("sortBy", "name")
    ns.Workspace.Refresh()
    T.eq(names(g), "Briscol Dawnguard Ironfell Quickblade")
    ns.Party.Set("showPlayer", true)
    ns.Workspace.Refresh()
    T.eq(names(g), "Livename Briscol Dawnguard Ironfell Quickblade", "yourself first")
    ns.Party.Set("showPlayer", false)
    ns.Workspace.Refresh()
    T.eq(names(g), "Briscol Dawnguard Ironfell Quickblade", "and gone again")
end)

T.test("groups: the raid shows two groups, one when the page shows one, in the page's direction", function()
    local _, ns = load()
    open(ns, "raid")
    local g = group(ns)
    T.eq(names(g), "Livename Dawnguard Ironfell Quickblade Pinno Frostweaver Soulbinder Dawnwhisper Wildstrider Ashen")
    local n = ns.Raid.Editing()
    ns.Raid.Set("groups", 1, n)
    ns.Workspace.Refresh()
    T.eq(names(g), "Livename Dawnguard Ironfell Quickblade Pinno")
    ns.Raid.Set("groups", 8, n)
    ns.Raid.Set("direction", "rows", n)
    ns.Workspace.Refresh()
    T.eq(names(g), "Livename Frostweaver Dawnguard Soulbinder Ironfell Dawnwhisper Quickblade Wildstrider Pinno Ashen")
end)

T.test("groups: States shows each state and Cast each cast; other sections show everyone alive", function()
    local _, ns = load()
    ns.Party.Set("showPlayer", true)
    open(ns, "party", "States")
    local g = group(ns)
    local want = { Briscol = "offline", Dawnguard = "dead", Quickblade = "ghost" }
    for _, name in ipairs({ "Briscol", "Dawnguard", "Ironfell", "Quickblade", "Livename" }) do
        T.eq(tileOf(g, name).Frame().memberState, want[name], name)
    end
    T.truthy(tileOf(g, "Ironfell").Frame().aggro.layer:IsShown(), "aggro")

    section(ns, "Cast")
    for _, name in ipairs({ "Briscol", "Dawnguard", "Ironfell", "Quickblade", "Livename" }) do
        local tile = tileOf(g, name)
        T.isnil(tile.Frame().memberState, name .. " is alive")
        local cast
        for _, p in ipairs(tile.Parts()) do cast = cast or p.cast end
        T.truthy(cast.holder:IsVisible(), name .. " casts")
    end
    section(ns, "General")
    for _, name in ipairs({ "Briscol", "Dawnguard", "Quickblade", "Livename" }) do
        for _, p in ipairs(tileOf(g, name).Parts()) do
            if p.cast then T.falsy(p.cast.holder:IsVisible(), name .. "'s cast is gone") end
        end
    end

    open(ns, "raid", "States")
    g = group(ns)
    T.eq(tileOf(g, "Dawnguard").Frame().memberState, "dead")
    T.eq(tileOf(g, "Quickblade").Frame().memberState, "offline")
    T.eq(tileOf(g, "Pinno").Frame().memberState, "ghost")
end)

T.test("groups: Class, the health states, Hit and Heal move one member, yourself when shown", function()
    local _, ns = load()
    open(ns, "party")
    local g, b = group(ns), band(ns)
    local iron = tileOf(g, "Ironfell")
    T.eq(percent(iron), "74%")
    ns.Controls.Set(b.health, "low")
    T.eq(percent(iron), "25%")
    click(b.hit.hit)
    T.eq(percent(iron), "5%")
    click(b.heal.hit)
    T.eq(percent(iron), "25%")
    ns.Controls.Set(b.class, "ROGUE")
    T.eq(iron.ClassToken(), "ROGUE")
    T.eq(percent(tileOf(g, "Quickblade")), "96%", "nobody else")
    ns.Party.Set("showPlayer", true)
    ns.Workspace.Refresh()
    T.eq(percent(iron), "31%", "his own again")
    T.eq(percent(tileOf(g, "Livename")), "25%")
    ns.Controls.Set(b.class, "own")
    T.eq(tileOf(g, "Livename").ClassToken(), "DRUID", "your class")
    ns.Workspace.Close()

    open(ns, "raid")
    T.eq(percent(tileOf(group(ns), "Livename")), "74%", "the inputs started over")
end)

T.test("groups: aura rows fill to the count set, private slots too", function()
    local _, ns = load()
    ns.Party.Set("buff.count", 7)
    open(ns, "party", "Auras")
    local g = group(ns)
    local set = ns.PlayerAuras.For("party.preview3").Set()
    local function shown(kind) return #set[kind].container.placed end
    T.eq(shown("buff"), 7)
    ns.Party.Set("buff.count", 2)
    ns.Party.Set("private.count", 4)
    ns.Workspace.Refresh()
    T.eq(shown("buff"), 2)
    T.truthy(set.private.slots[4]:IsVisible() and set.private.slots[4].sample, "four private icons")
    T.truthy(g)
end)

T.test("groups: a preview first opened in a fight is whole", function()
    local _, ns = load()
    stub.combat = true
    local was = _G.InCombatLockdown
    _G.InCombatLockdown = function() return true end
    open(ns, "party")
    local set = ns.PlayerAuras.For("party.preview3").Set()
    T.truthy(set.buff and set.buff:IsVisible(), "the buff row")
    ns.Party.Set("buff.size", 30)
    ns.Workspace.Refresh()
    T.truthy(set.buff.container.placed[1]:GetWidth() > 20, "and it follows a size")
    T.truthy(ns.GroupHeader.AuraIcons.Made(set.buff.container)[set.buff.container.placed[1]].paper, "in its look")
    _G.InCombatLockdown = was
end)

T.test("groups: a held slider draws one member at once and the others in turn, the release all of them", function()
    local _, ns = load()
    open(ns, "party")
    local g = group(ns)
    local key, held = nil, true
    local dragging, heldKey = ns.Controls.Dragging, ns.Workspace.HeldKey
    ns.Controls.Dragging = function() return held end
    ns.Workspace.HeldKey = function() return key end
    local function px(name) return math.floor(ns.Geometry.SizePx(tileOf(g, name).Frame().frame) + 0.5) end
    local was = px("Ironfell")
    ns.Party.Set("width", ns.Party.Settings().width + 40)
    key = "width"
    ns.Workspace.Preview()
    key = nil
    local wide = px("Ironfell")
    T.truthy(wide > was, "the member the inputs drive")
    T.eq(px("Quickblade"), was, "the last one waits")
    T.eq(g.Waiting(), 3)
    local step = g.host:GetScript("OnUpdate")
    for i = 1, 3 do step(g.host, 1 / 60) end
    T.eq(px("Quickblade"), wide, "three frames later it has followed")
    step(g.host, 1 / 60)
    T.isnil(g.host:GetScript("OnUpdate"), "and nothing runs at rest")

    ns.Party.Set("width", ns.Party.Settings().width - 40)
    key = "width"
    ns.Workspace.Preview()
    key, held = nil, false
    ns.Workspace.Refresh()
    for _, name in ipairs({ "Ironfell", "Dawnguard", "Briscol", "Quickblade" }) do T.eq(px(name), was, name) end
    T.eq(g.Waiting(), 0)
    ns.Controls.Dragging, ns.Workspace.HeldKey = dragging, heldKey
end)

T.test("groups: a page picked in an open window makes its members one a step", function()
    local _, ns = load()
    ns.Workspace.Open("general")
    ns.Workspace.GROW_MS = 0
    stub.RunTimers()
    local made, most, all = 0, 0, 0
    local real = ns.Player.New
    ns.Player.New = function(...)
        made = made + 1
        return real(...)
    end
    for _, id in ipairs({ "party", "raid" }) do
        ns.Workspace.Pick(id)
        for _ = 1, 60 do
            made = 0
            stub.RunTimersOnce()
            most, all = math.max(most, made), all + made
        end
    end
    ns.Player.New = real
    T.eq(most, 1, "instances made in a step")
    T.truthy(all >= 14, "four party members and ten of the raid: " .. all)
    open(ns, "raid")
    T.eq(names(group(ns)), "Livename Dawnguard Ironfell Quickblade Pinno Frostweaver Soulbinder Dawnwhisper Wildstrider Ashen")
end)

T.test("groups: building and drawing every preview registers no Daylight UI listener and starts no range read", function()
    local _, ns = load()
    ns.Workspace.Open("general")
    local on, watched, real, watch = {}, 0, ns.me.On, ns.Daylight.DruidBars.Watch
    ns.me.On = function(e, ...)
        -- The window's own, while it is open, are not the previews'.
        local from = debug.traceback("", 2)
        if from:find("WorkspaceGroupPreview") then on[#on + 1] = e .. from end
        return real(e, ...)
    end
    ns.Daylight.DruidBars.Watch = function(key, fn, ...)
        if fn then watched = watched + 1 end
        return watch(key, fn, ...)
    end

    -- The Portraits page's Player and Target are those pages' own previews (test_p3_preview_unit_parts).

    for _, p in ipairs({ "party", "raid" }) do
        open(ns, p)
        for _, b in ipairs(T.sections(ns.Workspace.Window())) do
            click(b)
            for _, tile in pairs((group(ns) or { tiles = {} }).tiles) do T.isnil(tile.Frame().rangeDriver, p .. ": a range driver") end
        end
        ns.Workspace.Close()
    end
    ns.me.On, ns.Daylight.DruidBars.Watch = real, watch
    T.eq(table.concat(on, "\n"), "", "listeners")
    T.eq(watched, 0, "druid bar watches")
end)

T.test("groups: every texture a preview names was loaded before its page", function()
    local _, ns = load()
    ns.Party.Set("showPlayer", true)
    ns.Warm.Finish()
    local held, missing, W = ns.Warm.State().held, {}, stub.Widget
    -- Only what a texture still wears once the click returns: Daylight UI names its own ready icon first, and the
    -- cut-out art replaces it in the same call.

    local worn = setmetatable({}, { __mode = "k" })
    local function drawn()
        for _, file in pairs(worn) do
            if not held[file] then missing[file] = true end
        end
    end
    local real = W.SetTexture
    W.SetTexture = function(self, file, ...)
        local named = type(file) == "string" and file:lower():find("interface") and file:lower() ~= ns.Media.WHITE:lower()
        worn[self] = named and file or nil
        return real(self, file, ...)
    end
    for _, p in ipairs({ "party", "raid", "portraits" }) do
        open(ns, p)
        drawn()
        for _, b in ipairs(T.sections(ns.Workspace.Window())) do
            if not THEIRS[b.text:GetText()] then
                click(b)
                drawn()
            end
        end
        ns.Workspace.Close()
    end
    W.SetTexture = real
    local list = {}
    for f in pairs(missing) do list[#list + 1] = f end
    table.sort(list)
    T.eq(table.concat(list, " "), "", "named, not loaded")
end)

T.test("groups: each aura group runs soonest to end first, at any count", function()
    local _, ns = load()
    local n = ns.Raid.Editing()
    ns.Party.Set("showPlayer", true)
    for _, key in ipairs({ "buff.count", "debuff.count" }) do
        ns.Party.Set(key, 10)
        ns.Raid.Set(key, 10, n)
    end
    for _, p in ipairs({ "party", "raid" }) do
        open(ns, p, "Auras")
        for fx, tile in pairs(group(ns).tiles) do
            local set = ns.PlayerAuras.For(tile.key).Set()
            for _, kind in ipairs({ "buff", "debuff" }) do
                for _, g in ipairs(set[kind] and set[kind].container.list or {}) do
                    local last = 0
                    for _, a in ipairs(g.shown) do
                        T.truthy(a.left > last, ("%s %s %s: %d after %d"):format(p, fx.UnitName, kind, a.left, last))
                        last = a.left
                    end
                end
            end
        end
    end
end)

-- Each choice, switch and color of a page: any two choices draw differently, in some section.
-- same names the choices that match live too. prepare(key) sets what a key needs to show.
local function choicesDiffer(ns, page, sections, settings, set, get, prepare, same)
    local alike = {}
    local keys = {}
    for key, spec in pairs(settings) do
        if spec == "switch" or spec == "color" or type(spec) == "table" and spec[1] then keys[#keys + 1] = key end
    end
    table.sort(keys)
    ns.WorkspacePreview.FitScale = function() return 1, false end
    for _, name in ipairs(sections) do
        open(ns, page, name)
        for _, key in ipairs(keys) do
            if alike[key] ~= false then
                local undo = prepare(key)
                local spec, was, seen, twins = settings[key], get(key), {}, {}
                local list = spec == "switch" and { true, false } or spec == "color" and { { 0.1, 0.9, 0.3 }, { 0.8, 0.2, 0.7 } } or spec
                for _, v in ipairs(list) do
                    set(key, v)
                    ns.Workspace.Preview()
                    local shot = table.concat(picture(group(ns).host), "\n")
                    if seen[shot] ~= nil then twins[#twins + 1] = tostring(seen[shot]) .. "=" .. tostring(v) end
                    seen[shot] = v
                end
                set(key, was)
                undo()
                alike[key] = twins[1] and table.concat(twins, ",") or false
            end
        end
    end
    local out = {}
    for key, v in pairs(alike) do if v then out[#out + 1] = key .. " " .. v end end
    table.sort(out)
    T.eq(table.concat(out, "; "), same, page .. ": choices that draw the same")
end

-- The live frames draw these alike too: Daylight UI's outline is Outline here, its filters are heals and every debuff, its incoming
-- heal look is Flat, and the private row follows a debuff row on the right.
local LIKE = "auraInk.outline general=OUTLINE; buff.filter daylight=heals; debuff.filter daylight=all; predict.look daylight=flat; private.side debuff=right"

-- Sets what key's choices need to show, and gives the way back.
local function preparing(settings, set, get)
    return function(key)
        local need = {}
        local base = key:match("^(.*)%.color$") or key:match("^(.*)%.from$") or key:match("^(.*)%.to$") or key:match("^(.*)%.custom$")
        if base and settings[base .. ".source"] then need[base .. ".source"] = "custom" end
        if key:find("wellAlpha") == nil and key:match("^%a+%.color$") and settings[key:match("^(%a+)") .. ".wellAlpha"] then
            need[key:match("^(%a+)") .. ".wellAlpha"] = 1
        end
        if key:find("^dispelTint") and key ~= "dispelTint.on" then need["dispelTint.on"] = true end
        for part in key:gmatch("()%.") do           -- a layer that ships at 0% or 0 px draws none of its choices
            local layer = key:sub(1, part - 1)
            if settings[layer .. ".alpha"] and get(layer .. ".alpha") == 0 then need[layer .. ".alpha"] = 0.6 end
            if settings[layer .. ".size"] and get(layer .. ".size") == 0 then need[layer .. ".size"] = 2 end
        end
        if key == "stripe.color" then need["fill.grain"] = 0.6 end
        if key:find("^cast%a+%.rim$") then need["castRim.source"] = "state" end
        if key == "auraBack.color" then need["auraBack.size"] = 2 end
        if key:find("%.shadowColor$") then need[key:gsub("Color$", "")] = true end
        if key:find("^private%.") and settings["private.count"] then need["private.count"] = 2 end
        for _, kind in ipairs({ "buff", "debuff", "cc", "private" }) do
            if key:find("^" .. kind .. "%.") and kind ~= "private" then need[kind .. ".count"] = 3 end
            if key == kind .. ".side" or key == kind .. ".grow" then need[kind .. ".anchor"] = "tile" end
        end
        if key:find("^auraPaper") then need["auraLook.style"] = "paper"
        elseif key:find("^aura%u") and not key:find("^auraLook") then need["auraLook.style"] = "quiet" end
        if key:find("^aura") then need["buff.count"], need["debuff.count"] = 3, 3 end
        if key == "auras.join" then need["debuff.anchor"], need["debuff.x"] = "tile", 0 end
        local was = {}
        for k, v in pairs(need) do was[k] = { get(k) } set(k, v) end
        return function() for k, v in pairs(was) do set(k, v[1]) end end
    end
end

T.test("groups: any two choices of a Party setting draw differently", function()
    local DUI, ns = load()
    healRows(DUI)
    ns.Party.Set("showPlayer", true)
    local set, get = ns.Party.Set, function(k) return ns.Party.Settings()[k] end
    choicesDiffer(ns, "party", { "General", "States", "Cast" }, ns.Party.SETTINGS, set, get,
        preparing(ns.Party.SETTINGS, set, get), LIKE)
end)

T.test("groups: any two choices of a Raid setting draw differently", function()
    local DUI, ns = load()
    healRows(DUI)
    local n = ns.Raid.Editing()
    local function set(k, v) return ns.Raid.Set(k, v, n) end
    local function get(k) return ns.Raid.Settings(n)[k] end
    choicesDiffer(ns, "raid", { "General", "States" }, ns.Raid.SETTINGS, set, get,
        preparing(ns.Raid.SETTINGS, set, get), LIKE)
end)

T.test("groups: any two choices of a Portraits setting draw differently", function()
    local _, ns = load()
    open(ns, "portraits")
    local host = ns.WorkspaceGroupPreview.Art().host
    for key, list in pairs({ collection = ns.Media.PORTRAIT_COLLECTIONS, fallback = { "face", "empty", "hide" },
        shape = { "bevel", "square" }, mirror = { true, false }, edgeSource = { "class", "graphite", "ivory", "custom" } }) do
        local was, seen = ns.Portrait.Get(key), {}
        ns.Daylight.SetOwn("portraits.edgeColor", { 0.9, 0.1, 0.6 })
        for _, v in ipairs(list) do
            ns.Daylight.SetOwn("portraits." .. key, v)
            ns.Workspace.Preview()
            local shot = table.concat(picture(host), "\n")
            T.isnil(seen[shot], key .. ": " .. tostring(v) .. " draws as " .. tostring(seen[shot]))
            seen[shot] = tostring(v)
        end
        ns.Daylight.SetOwn("portraits." .. key, was)
    end
end)

T.test("groups: Portraits draws its art, off or on, and follows its settings", function()
    local _, ns = load()
    open(ns, "portraits")
    local art = ns.WorkspaceGroupPreview.Art()
    for i = 1, 5 do T.truthy(art[i].part.Box():IsVisible(), "art " .. i) end
    T.falsy(ns.Portrait.On("player"), "the live snapshot stays off")
    ns.Daylight.SetOwn("portraits.fallback", "hide")
    ns.Workspace.Refresh()
    T.falsy(art[5].part.Box():IsVisible(), "a creature with No portrait")
    T.truthy(art[4].part.Box():IsVisible())
    ns.Daylight.SetOwn("portraits.fallback", "face")

    for _, c in ipairs({ { "Player", "player" }, { "Target", "target" } }) do
        ns.Daylight.SetOwn("portraits." .. c[2], true)          -- they ship off: the eyes stand there
        section(ns, c[1])
        local tile = ns.Workspace.PreviewOf().instance()
        local box
        for _, p in ipairs(tile.Parts()) do if p.Box then box = p.Box() end end
        T.truthy(box and box:IsVisible(), c[1] .. ": its portrait")
        local w = box:GetWidth()
        ns.Daylight.SetOwn("portraits." .. c[2] .. "Size", 60)
        ns.Workspace.Refresh()
        T.truthy(box:GetWidth() > w, c[1] .. ": its size")
        ns.Daylight.SetOwn("portraits." .. c[2], false)
        ns.Workspace.Refresh()
        T.falsy(box:IsVisible(), c[1] .. ": its own switch")
    end
    section(ns, "Party")
    local box
    for _, p in ipairs(tileOf(group(ns), "Ironfell").Parts()) do if p.Box then box = p.Box() end end
    T.truthy(box and box:IsVisible(), "Party: a member's portrait")
end)

-- What Daylight UI's own sample raid tile listens for on retail, where it shows another phase (TileInfo.lua TI.Register).
local THEIRS = { UNIT_PHASE = true, UNIT_CTR_OPTIONS = true, UNIT_OTHER_PARTY_CHANGED = true, UNIT_MAX_HEALTH_MODIFIERS_CHANGED = true }

T.test("groups: no preview reads a unit, registers an event, takes a template or writes a store", function()
    local DUI, ns = load({ on = { "party", "raid" } })
    local pages = { { "party" }, { "raid" }, { "portraits" } }
    for _, p in ipairs(pages) do
        open(ns, p[1])
        for _, b in ipairs(T.sections(ns.Workspace.Window())) do click(b) end
        ns.Workspace.Close()
    end

    -- Every Daylight UI border and glow that can follow the class does.

    for key, v in pairs({ borderColor = "class", glow = "soft", glowColor = "class" }) do DUI:Set("general", key, v) end
    local saved = plain(_G.DaylightUIDB)
    local asked, kept = {}, {}
    for k, fn in pairs(_G) do
        if type(k) == "string" and k:find("^Unit") and type(fn) == "function" then
            kept[k] = fn
            _G[k] = function(u, ...)
                -- The fake game's GetCreatureDifficultyColor(level) compares with the player's level. The
                -- column's own inputs, outside the previews, take the player's class.
                local from = debug.traceback("", 2)
                if from:find("WorkspaceGroupPreview") and not (k == "UnitLevel" and u == "player") then
                    asked[#asked + 1] = k .. " " .. tostring(u) .. from:sub(1, 700)
                end
                return fn(u, ...)
            end
        end
    end
    local function clear() for i = #asked, 1, -1 do asked[i] = nil end end
    for _, p in ipairs(pages) do
        open(ns, p[1])
        for _, tab in ipairs(T.sections(ns.Workspace.Window())) do
            click(tab)
            clear()
            local at = p[1] .. " / " .. tab.text:GetText() .. ": "
            ns.Workspace.Preview()
            T.eq(table.concat(asked, "\n"), "", at .. "a draw")
            local b = band(ns)
            if b.health.frame:IsShown() then
                for _, h in ipairs({ "full", "low", "combat" }) do ns.WorkspacePreview.SetHealth(h) end
                ns.WorkspacePreview.Hit()
                ns.WorkspacePreview.Heal()
            end
            if b.class.frame:IsShown() then
                ns.WorkspacePreview.SetClass("ROGUE")
                ns.WorkspacePreview.SetClass("own")
            end
            T.eq(table.concat(asked, "\n"), "", at .. "an input")
        end
        local function walk(fr)
            for _, heard in ipairs({ fr.__events or {}, fr.__unitEvents or {} }) do
                for event in pairs(heard) do T.truthy(fr.test and THEIRS[event], p[1] .. ": an event: " .. event) end
            end
            T.falsy(tostring(fr.__template):find("Secure"), p[1] .. ": a secure template")
            for _, kid in ipairs({ fr:GetChildren() }) do walk(kid) end
        end
        for key, w in pairs(ns.Workspace.Window().fits) do if type(key) == "function" then walk(w.frame) end end
        ns.Workspace.Close()
    end
    for k, fn in pairs(kept) do _G[k] = fn end
    T.eq(table.concat(diff(saved, plain(_G.DaylightUIDB)), " "), "", "no store written")
end)
