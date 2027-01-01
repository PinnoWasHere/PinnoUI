local stub = require("stub")
local Client = require("aura_client")
local W = require("target_world")

-- The Player's and the Target's picture: the eyes, a figure, the round portrait or none, one at a time (Portrait.Picture), with the
-- aura rows clear of it. Then the layer each piece draws in (Look/Layers.lua).

local BUFF = { id = 1, icon = "renew", spellId = 1, left = 15, dur = 15, mine = true }
local DEBUFF = { id = 2, icon = "rend", spellId = 2, left = 12, dur = 12, mine = true, harmful = true }
local CHOICES = { "eyes", "breakout", "splash", "round", "none" }

local function box(I)
    for _, p in ipairs(I.Parts()) do if p.Box then return p.Box() end end
end

-- The world with both frames on, the target a player's (a creature has no figure). before(db) sets up the saved profile.
local function world(unit, before)
    local back
    local _, ns = W.load({ target = W.ally({ class = "WARRIOR" }), before = function() back = Client.Install() end })
    local db = ns.mod.db
    db.player.enabled = true
    if before then before(db) end
    ns.Player.Apply()
    ns.Portrait.Apply()
    local w = { ns = ns, unit = unit, art = {} }
    w.I = unit == "target" and ns.Player.Target or ns.Player.Production
    w.M = unit == "target" and ns.Player.Target or ns.Player
    w.set = unit == "target" and ns.PlayerAuras.For("target", "target").Set() or ns.PlayerAuras.Set()
    w.f = w.I.Frame()

    -- The art as it is drawn from here on: its frame, and how far its top is over the body's, px.
    local eyes, figure = ns.Render.EyePanelPaint, ns.Render.FigurePaint
    ns.Render.EyePanelPaint = function(e, o)
        if e.frame:GetParent() and w.mine(e.frame) then w.art.eyes = { frame = e.frame, top = o.h } end
        return eyes(e, o)
    end
    ns.Render.FigurePaint = function(e, file, fw, fh, o)
        if w.mine(e.frame) then w.art.figure = { frame = e.frame, top = fh - o.y } end
        return figure(e, file, fw, fh, o)
    end
    function w.mine(frame)
        while frame do
            if frame == w.f.frame then return true end
            frame = frame:GetParent()
        end
        return false
    end
    function w.Pick(id) ns.Portrait.Pick(unit, w.M, id) end
    function w.Picture() return ns.Portrait.Picture(unit, w.M) end
    function w.Done()
        ns.Render.EyePanelPaint, ns.Render.FigurePaint = eyes, figure
        back()
    end
    Client.Update({ [unit] = { auras = { BUFF, DEBUFF }, canAssist = unit == "player" } })
    w.I.Set("eyes.alpha", 0.99)        -- paints the art once, so w.art has it
    return w
end

local affecting = UnitAffectingCombat
local function run(frame)
    if frame.__scripts and frame.__scripts.OnUpdate then stub.RunOnUpdate(frame, 1) end
    for _, c in ipairs({ frame:GetChildren() }) do run(c) end
end
local function fight(w, on)
    UnitAffectingCombat = on and function() return true end or affecting
    if on then stub.EnterCombat() else stub.LeaveCombat() end
    w.ns.Player.Fighting(on)
    stub.FireEvent("UNIT_FLAGS", "target")
    for _ = 1, 3 do run(w.f.frame) end
end

-- What is drawn: the pieces of art and the portrait that show.
local function shown(w)
    local out = {}
    for _, kind in ipairs({ "eyes", "figure" }) do
        if w.art[kind] and w.art[kind].frame:IsShown() then out[#out + 1] = kind end
    end
    if box(w.I):IsShown() then out[#out + 1] = "round" end
    return table.concat(out, " ")
end

-- How far the lowest of the rows above is over the frame's top, px.
local function low(w)
    local _, rel, _, _, y = w.set.debuff:GetPoint(1)
    T.eq(rel, w.f.frame)
    return stub.Plain(y) / w.ns.Geometry.Px(w.f.frame, 1)
end

local function clear(w, what)
    local row = low(w)
    T.truthy(row >= 0, what .. ": off the health bar, " .. row)
    for kind, a in pairs(w.art) do
        if a.frame:IsShown() then T.truthy(row >= a.top - 0.5, ("%s: the rows at %.1f, the %s up to %.1f"):format(what, row, kind, a.top)) end
    end
end

local REST = { eyes = "eyes", breakout = "eyes", splash = "figure", round = "round", none = "" }
local FIGHT = { eyes = "eyes", breakout = "figure", splash = "figure", round = "round", none = "" }

for _, unit in ipairs({ "player", "target" }) do
    T.test("picture: the " .. unit .. " has one at a time, and its rows stand clear of it at rest, in a fight and after a switch", function()
        local w = world(unit)
        T.eq(w.Picture(), "eyes", "the default")
        local at = {}
        for _, from in ipairs(CHOICES) do
            for _, to in ipairs(CHOICES) do
                w.Pick(from)
                w.Pick(to)
                local what = unit .. ", " .. from .. " to " .. to
                T.eq(w.Picture(), to)
                T.eq(shown(w), REST[to], what)
                clear(w, what)
                T.near(low(w), at[to] or low(w), 0.01, what .. ": the same place from any other")
                at[to] = low(w)
            end
        end
        T.near(at.round, at.none, 0.01, "without art on the frame's top edge")
        T.truthy(at.round < at.eyes and at.round < at.splash, "lower than over art")
        for _, id in ipairs(CHOICES) do
            w.Pick(id)
            fight(w, true)
            T.eq(shown(w), FIGHT[id], unit .. ", in a fight: " .. id)
            clear(w, unit .. ", in a fight: " .. id)
            fight(w, false)
            T.eq(shown(w), REST[id], unit .. ", after it: " .. id)
            clear(w, unit .. ", after it: " .. id)
            T.near(low(w), at[id], 0.01)
        end
        T.eq(table.concat(stub.errors, "\n"), "")
        w.Done()
    end)

    T.test("picture: the " .. unit .. "'s round portrait wins where a profile has both, and the art comes back as it was", function()
        local w = world(unit, function(db) db.portraits[unit] = true end)
        w.I.Set("eyes.art", "splash")
        w.I.Set("eyes.figure.scale", 1.2)
        T.eq(w.Picture(), "round")
        T.eq(shown(w), "round")
        T.eq(w.I.Store()["eyes.on"], true, "the saved art stays")
        w.ns.Daylight.SetOwn("portraits." .. unit, false)
        T.eq(w.Picture(), "splash")
        T.eq(shown(w), "figure")
        T.eq(w.I.Store()["eyes.figure.scale"], 1.2)
        w.ns.Daylight.SetOwn("portraits." .. unit .. "Size", 52)
        w.Pick("round")
        T.eq(w.ns.Portrait.Get(unit .. "Size"), 52)
        T.eq(w.I.Store()["eyes.art"], "splash")
        T.eq(table.concat(stub.errors, "\n"), "")
        w.Done()
    end)

    T.test("picture: a pick for the " .. unit .. " in a fight never shows two", function()
        local w = world(unit)
        w.Pick("round")
        fight(w, true)
        w.Pick("splash")
        T.truthy(shown(w) == "round" or shown(w) == "figure", "one: " .. shown(w))
        fight(w, false)
        T.eq(shown(w), "figure")
        clear(w, "after the fight")
        T.eq(table.concat(stub.errors, "\n"), "")
        w.Done()
    end)

    T.test("picture: the " .. unit .. "'s old one fades out as the new one fades in", function()
        stub.timeAnimations = true
        local w = world(unit)
        stub.Advance(1)
        stub.RunTimers()
        local eyes = w.art.eyes.frame
        for _, step in ipairs({ { "round", eyes, box(w.I) }, { "eyes", box(w.I), eyes } }) do
            local id, old, new = unpack(step)
            w.Pick(id)
            T.truthy(old:IsShown() and stub.AnimatedAlpha(old) > 0.9, id .. ": the old one is still there")
            T.truthy(new:IsShown() and stub.AnimatedAlpha(new) < 0.1, id .. ": the new one is not yet")
            stub.Advance(1)
            stub.RunTimers()
            T.falsy(old:IsShown(), id .. ": gone")
            T.near(stub.AnimatedAlpha(new), 1, 1e-6, id .. ": there")
        end
        stub.timeAnimations = nil
        T.eq(table.concat(stub.errors, "\n"), "")
        w.Done()
    end)
end

T.test("picture: art put away with no target up leaves no gap under the rows of one taken in a fight", function()
    for _, id in ipairs({ "round", "none" }) do
        local w = world("target")
        w.Pick(id)
        local want = low(w)
        w.Pick("eyes")
        W.retarget(nil)
        w.Pick(id)
        fight(w, true)
        W.retarget(W.ally({ class = "WARRIOR" }))
        T.near(low(w), want, 0.01, id .. ", in the fight")
        fight(w, false)
        T.near(low(w), want, 0.01, id .. ", after it")
        T.eq(table.concat(stub.errors, "\n"), "")
        w.Done()
    end
end)

-- == Layers ==

local RANK = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5 }

-- Every frame under frame, itself included.
local function each(frame, fn)
    fn(frame)
    for _, c in ipairs({ frame:GetChildren() }) do each(c, fn) end
end

for _, unit in ipairs({ "player", "target" }) do
    T.test("layers: everything of the " .. unit .. " is under the map and other windows until the player says otherwise", function()
        local w = world(unit)
        for _, id in ipairs(CHOICES) do
            w.Pick(id)
            each(w.f.frame, function(f)
                if not f:IsVisible() then return end
                T.truthy((RANK[f:GetFrameStrata()] or 9) < RANK.MEDIUM, id .. ": " .. tostring(f:GetName()) .. " on " .. tostring(f:GetFrameStrata()))
            end)
        end
        w.Done()
    end)

    T.test("layers: the " .. unit .. "'s bars that stand on their own are with its frame too", function()
        local w = world(unit)
        for key, v in pairs({ ["cast.at"] = "free", powerAt = "free", ["swing.attach"] = false }) do w.I.Set(key, v) end
        local found = { w.f.powerHolder }
        found[#found + 1] = w.I.cast.holder
        for i, h in ipairs(found) do T.eq(h:GetFrameStrata(), "LOW", i) end
        T.truthy(#found >= 2, "the power bar and the cast bar: " .. #found)
        w.Done()
    end)

    T.test("layers: the " .. unit .. "'s pieces each go to the layer picked and back, in one order", function()
        local w = world(unit)
        local own = w.ns.Daylight.SetOwn
        w.Pick("round")
        local pieces = {
            { frame = w.art.eyes.frame, set = function(v) w.I.Set("eyes.layer", v) end },
            { frame = box(w.I), set = function(v) own("portraits." .. unit .. "Layer", v) end },
            { frame = w.set.debuff, set = function(v) w.I.Set("auras.debuffLayer", v) end },
            { frame = w.set.buff, set = function(v) w.I.Set("auras.buffLayer", v) end },
        }
        for _, p in ipairs(pieces) do p.was = p.frame:GetFrameLevel() end
        for _, layer in ipairs({ "HIGH", "BACKGROUND", "DIALOG" }) do
            for i, p in ipairs(pieces) do
                p.set(layer)
                T.eq(p.frame:GetFrameStrata(), layer, i .. " on " .. layer)
            end
            for i = 2, #pieces do
                local top = 0
                each(pieces[i - 1].frame, function(f) top = math.max(top, f:GetFrameLevel()) end)
                T.truthy(pieces[i].frame:GetFrameLevel() > top, i .. " over " .. i - 1 .. ": " .. pieces[i].frame:GetFrameLevel() .. ", " .. top)
            end
        end
        for i, p in ipairs(pieces) do
            p.set(nil)
            p.set("LOW")
            T.eq(p.frame:GetFrameStrata(), w.f.frame:GetFrameStrata(), i .. " back")
            T.eq(p.frame:GetFrameLevel(), p.was, i .. " at its own level")
        end
        T.eq(table.concat(stub.errors, "\n"), "")
        w.Done()
    end)

    T.test("layers: a buff layer picked for the " .. unit .. " in a fight waits until it ends", function()
        local w = world(unit)
        fight(w, true)
        w.I.Set("auras.buffLayer", "HIGH")
        T.eq(w.set.buff:GetFrameStrata(), "LOW")
        fight(w, false)
        T.eq(w.set.buff:GetFrameStrata(), "HIGH")
        T.eq(table.concat(stub.errors, "\n"), "")
        w.Done()
    end)
end

-- == The pages ==

-- The labels of a page's controls that show on section.
local function labels(ns, page, section)
    ns.Workspace.Open(page)
    T.truthy(ns.Workspace.Reveal({ page = page, section = section }))
    local out = {}
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            local label = c and (c.o.label or c.kind == "action" and c.text:GetText())
            if label and not (c.o.hidden and c.o.hidden()) then out[label] = c end
        end
    end
    return out
end

for _, unit in ipairs({ "player", "target" }) do
    T.test("picture: the " .. unit .. "'s pages show the settings of the one picked, and nothing twice", function()
        local w = world(unit)
        local art = { "Art layer", "Eye panel opacity", "Height at rest (px)" }
        local figure, round = { "Figure size (%)", "Figure X" }, { "Portrait layer", "Side", "Size (px)", "Portrait X" }
        local function expect(seen, list, on, what)
            for _, l in ipairs(list) do T.eq(seen[l] ~= nil, on, what .. ": " .. l) end
        end
        for _, id in ipairs(CHOICES) do
            local own = labels(w.ns, unit, "appearance")
            own.Portrait.o.set(id)
            T.eq(w.Picture(), id)
            own = labels(w.ns, unit, "appearance")
            T.eq(own.Portrait.o.get(), id)
            T.falsy(own["Show the art"] or own["Class art"], "the old switches")
            expect(own, art, id ~= "round" and id ~= "none", id)
            expect(own, figure, id == "breakout" or id == "splash", id)
            T.eq(own["Round portrait settings"] ~= nil, id == "round", id .. ": the way to the portrait's page")
            local theirs = labels(w.ns, "portraits", unit)
            T.eq(theirs.Portrait.o.get(), id, "the same on the Portraits page")
            expect(theirs, round, id == "round", id)
        end
        labels(w.ns, unit, "appearance").Portrait.o.reset.run()
        T.eq(w.Picture(), "eyes", "reset")
        w.Pick("round")
        labels(w.ns, unit, "appearance")["Round portrait settings"].o.run()
        T.eq(w.ns.Workspace.Window().shown, "portraits")
        w.ns.Workspace.Close()
        T.eq(table.concat(stub.errors, "\n"), "")
        w.Done()
    end)
end
