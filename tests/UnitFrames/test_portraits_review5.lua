local stub = require("stub")
local W = require("target_world")
local PW = require("party_world")
local scan = require("secret_scan")
local drawn = require("drawn")
require("former_look").Use()

-- Review round 5 (docs/tasks/p3-portraits-review5.md): unrelated portrait events, interrupted
-- mask construction, a layout failing inside Party's relayout, an invalid edge pigment, secret
-- status settings, switch predicates, a refused status icon, a placement failing outside the
-- portrait, partial construction, a failed snapshot read and a mask call that raises after it
-- worked.

local REF = 1.2

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function errors()
    local text = table.concat(stub.errors, "\n")
    stub.errors = {}
    return text
end

local function load(o)
    o = o or {}
    local DUI, ns = W.load({ target = o.target == nil and W.ally() or o.target or nil, before = o.before })
    if o.beforePlayer then o.beforePlayer(ns) end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    if o.set then o.set(ns.mod.db.portraits) end
    if o.portraits ~= false then
        ns.mod.db.portraits.enabled = true
        ns.Portrait.Apply()
    end
    return DUI, ns
end

local function partOf(inst)
    for _, p in ipairs(inst.Parts() or {}) do
        if p.Box then return p end
    end
end

-- The masks texture t wears: a set, their count, and whether one is worn twice.
local function masksOf(t)
    local seen, n, twice = {}, 0, false
    for i = 1, t:GetNumMaskTextures() do
        local mk = t:GetMaskTexture(i)
        if seen[mk] then twice = true end
        seen[mk] = true
        n = n + 1
    end
    return seen, n, twice
end

local function wearsBoth(h, t, what)
    local seen, n, twice = masksOf(t)
    T.truthy(h.chassis and seen[h.chassis], what .. ": the chassis mask")
    T.truthy(h.tails and seen[h.tails[1]], what .. ": the tail mask")
    T.eq(n, 2, what .. ": two masks")
    T.falsy(twice, what .. ": none twice")
end

-- Whether the portrait shows only whole: shown art and well wear both masks.
local function neverShort(ns, h, box, what)
    if box:IsShown() and h.art and h.art:IsShown() then
        wearsBoth(h, h.art, what .. ": the shown art")
        if h.well then wearsBoth(h, h.well, what .. ": the well") end
        T.truthy(ns.Render.HousingWhole(h), what .. ": whole")
    end
end

local function anchors(r) return r:GetNumPoints() end

-- A region's width in px, measured on screen against frame f's own width.
local function widthPx(r, f)
    local o, fo = drawn.own(r), drawn.own(f.frame)
    if not (o and fo) then return 0 end
    return (o.r - o.l) / (fo.r - fo.l) * f.frame:GetWidth() * f.px.k
end

-- Ordinary path. Unrelated portrait events draw nothing: UNIT_PORTRAIT_UPDATE and
-- UNIT_MODEL_CHANGED reach only the portrait of their unit, as Daylight UI registers both per
-- unit (UnitFrames.lua:6797, 6806, 6813). PORTRAITS_UPDATED redraws every portrait.

T.test("portraits review5 ordinary: an unrelated unit's portrait event draws no portrait", function()
    local _, ns = PW.Load()
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    ns.mod.db.target.enabled = true
    ns.Player.Target.Apply()
    stub.SetUnits({ target = W.ally() })
    W.retarget(stub.units.target)
    ns.Daylight.SetOwn("portraits.enabled", true)
    local real, calls = ns.Render.HousingArt, {}
    ns.Render.HousingArt = function(h, o)
        calls[#calls + 1] = h
        return real(h, o)
    end
    local ok, err = pcall(function()
        local function count(event, unit)
            calls = {}
            stub.FireEvent(event, unit)
            return #calls
        end
        local drawn = count("PORTRAITS_UPDATED")
        T.truthy(drawn >= 4, "the client's redraw reaches every portrait: " .. drawn)
        T.eq(count("UNIT_PORTRAIT_UPDATE", "nameplate3"), 0, "a nameplate's portrait update")
        T.eq(count("UNIT_MODEL_CHANGED", "nameplate3"), 0, "a nameplate's model change")
        T.eq(count("UNIT_PORTRAIT_UPDATE", "player"), 1, "the player's portrait update draws the player's")
        T.eq(calls[1], partOf(ns.Player.Production).Box().housing, "the player's housing")
        T.eq(count("UNIT_PORTRAIT_UPDATE", "party1"), 1, "a member's update draws that member's")
    end)
    ns.Render.HousingArt = real
    T.truthy(ok, tostring(err))
    PW.Clean()
end)

-- High 1. A chassis or tail mask whose making, anchoring or first image raised is made and worn
-- by the next refresh, with and without the well; the layer is never whole before that.

-- Makes the nth mask texture box makes raise once, in mode "create", "anchor" or "image".
local function breakMask(box, nth, mode)
    local make, state, made = box.CreateMaskTexture, { raised = false }, 0
    box.CreateMaskTexture = function(self, ...)
        made = made + 1
        if made ~= nth or state.raised then return make(self, ...) end
        if mode == "create" then
            state.raised = true
            error("injected mask create failure")
        end
        local mk = make(self, ...)
        local method = mode == "anchor" and "SetPoint" or "SetTexture"
        local real = mk[method]
        mk[method] = function(m, ...)
            if not state.raised then
                state.raised = true
                error("injected mask " .. mode .. " failure")
            end
            return real(m, ...)
        end
        return mk
    end
    return state
end

T.test("portraits review5 1: an interrupted mask construction is finished by the next refresh", function()
    for _, alpha in ipairs({ 0.85, 0 }) do
        for _, nth in ipairs({ 1, 2 }) do
            for _, mode in ipairs({ "create", "anchor", "image" }) do
                local what = ("housing %s, mask %d, %s"):format(alpha, nth, mode)
                local _, ns = load({ portraits = false, set = function(p) p.housingAlpha = alpha end })
                local box = partOf(ns.Player.Production).Box()
                local h = box.housing
                local state = breakMask(box, nth, mode)
                ns.Daylight.SetOwn("portraits.enabled", true)
                T.truthy(state.raised, what .. ": raised")
                T.truthy(errors():find("injected mask", 1, true), what .. ": reported")
                neverShort(ns, h, box, what .. ": after the failure")
                if not box:IsShown() then T.falsy(ns.Render.HousingWhole(h), what .. ": not whole while hidden") end
                for i = 1, 3 do
                    stub.FireEvent("UNIT_PORTRAIT_UPDATE", "player")
                    T.truthy(box:IsShown() and h.art:IsShown(), what .. ", refresh " .. i .. ": shows")
                    wearsBoth(h, h.art, what .. ", refresh " .. i .. ": the art")
                    if alpha > 0 then wearsBoth(h, h.well, what .. ", refresh " .. i .. ": the well") end
                    T.truthy(ns.Render.HousingWhole(h), what .. ", refresh " .. i .. ": whole")
                end
                ns.Daylight.SetOwn("portraits.enabled", false)
                ns.Daylight.SetOwn("portraits.enabled", true)
                wearsBoth(h, h.art, what .. ", off and on: the art")
                if alpha > 0 then wearsBoth(h, h.well, what .. ", off and on: the well") end
                T.eq(errors(), "", what)
            end
        end
    end
end)

-- High 2. A portrait layout that raises inside Party's relayout of its tiles is reported and
-- hides that portrait; Party keeps running, and the next refresh lays the portrait out.

T.test("portraits review5 2: a member's portrait layout raising in Party's relayout never stops Party", function()
    local _, ns = PW.Load()
    ns.Daylight.SetOwn("portraits.enabled", true)
    T.truthy(ns.Party.StoodIn(), "Party running")
    local tile = ns.Party.Tile(2)
    local part = partOf(tile)
    local box = part.Box()
    local calls, set = 0, box.SetPoint
    box.SetPoint = function(self, ...)
        calls = calls + 1
        if calls == 2 then error("injected second party layout failure") end
        return set(self, ...)
    end
    ns.Daylight.SetOwn("portraits.partySize", 40)
    T.truthy(calls >= 2, "the second layout ran: " .. calls)
    T.truthy(errors():find("injected second party layout failure", 1, true), "reported")
    box.SetPoint = nil
    T.truthy(ns.Party.StoodIn(), "Party still running")
    T.eq(ns.Party.Why(), nil, "no reason to stop")
    if anchors(box) == 0 then T.isnil(part.Spot(), "no spot for an unplaced box") end
    stub.FireEvent("UNIT_PORTRAIT_UPDATE", tile.unit)
    T.eq(anchors(box), 1, "anchored again")
    local k = tile.Frame().px.k
    near(box:GetWidth() * k, math.floor(40 * k / REF + 0.5), "at the new size", 1e-6)
    T.truthy(box:IsShown(), "drawn")
    T.eq(errors(), "")
    PW.Clean()
end)

T.test("portraits review5 2: a spot is given only for a portrait placed to its layout's end", function()
    local _, ns = load()
    local inst = ns.Player.Production
    local part = partOf(inst)
    local box = part.Box()
    T.truthy(part.Spot(), "a spot while drawn")
    local set = box.SetPoint
    box.SetPoint = function() error("injected first layout failure") end
    ns.Daylight.SetOwn("portraits.playerSize", 50)
    T.truthy(errors():find("injected first layout failure", 1, true), "reported")
    T.eq(anchors(box), 0, "unplaced")
    T.isnil(part.Spot(), "no spot")
    local s, f = inst.Frame().status, inst.Frame()
    if s.icons.leader:GetNumPoints() > 0 then
        T.truthy(select(2, s.icons.leader:GetPoint(1)) ~= box, "the crown is not on an unplaced box")
    end
    box.SetPoint = set
    stub.FireEvent("UNIT_PORTRAIT_UPDATE", "player")
    T.eq(anchors(box), 1, "placed")
    T.truthy(part.Spot() and part.Spot().size == math.floor(50 * f.px.k / REF + 0.5), "the spot at the new size")
    T.eq(errors(), "")
end)

-- High 3. The class or reaction pigment is validated before it is read: a NaN, out-of-range or
-- secret color, or a secret pair, draws the graphite edge.

T.test("portraits review5 3: an invalid or secret edge pigment draws graphite and never reaches the strokes", function()
    local _, ns = load({ target = W.mob({ tapped = true }) })
    local P = ns.Portrait
    local graphite = ns.Style.PORTRAIT.edge.graphite
    local nan = 0 / 0
    local bad = {
        { { nan, 0.2, 0.3 } }, { { 0.2, math.huge, 0.3 } }, { { 1.5, 0.2, 0.3 } },
        { stub.Secret({ 0.1, 0.2, 0.3 }) }, { { stub.Secret(0.1), 0.2, 0.3 } },
    }
    for i, pair in ipairs(bad) do
        local ok, c = pcall(P.EdgeColor, function() return pair end)
        T.truthy(ok, i .. ": no error: " .. tostring(c))
        T.eq(c, graphite, i .. ": graphite")
    end
    local ok, c = pcall(P.EdgeColor, function() return stub.Secret({ { 0.1, 0.2, 0.3 } }) end)
    T.truthy(ok and c == graphite, "a secret pair: graphite")
    ok, c = pcall(P.EdgeColor, function() return { { 0.1, 0.2, 0.3 } } end)
    T.truthy(ok and c[1] == 0.1 and c[2] == 0.2 and c[3] == 0.3, "a plain pigment kept")

    -- Drawn: the tapped creature's edge with a NaN pigment paints only finite colors.

    local inst = ns.Player.Target
    local h = partOf(inst).Box().housing
    local real = inst.BodyPair
    inst.BodyPair = function() return function() return { { nan, 0.2, 0.3 }, { nan, 0.2, 0.3 } } end end
    stub.FireEvent("UNIT_FACTION", "target")
    inst.BodyPair = real
    local shown, finite = 0, true
    ns.Render.HousingAny(h, function(r)
        if r.GetVertexColor and r:IsShown() then
            shown = shown + 1
            for _, v in ipairs({ r:GetVertexColor() }) do
                if v ~= v then finite = false end
            end
        end
        return false
    end)
    T.truthy(shown > 0, "strokes drawn: " .. shown)
    T.truthy(finite, "every drawn color finite")
    T.eq(errors(), "")
end)

-- High 4. Secret status settings never reach arithmetic: on a portrait the icons take their
-- size from it whatever Icon size holds, home they take the default, and a secret settings
-- container sends them home at the default.

T.test("portraits review5 4: secret Icon size, group and level offsets during a resize and going home", function()
    local _, ns = load({ before = function()
        stub.units.player.pvp, stub.units.player.leader = true, true
        stub.resting = true
    end })
    local inst = ns.Player.Production
    local f = inst.Frame()
    local s, k = f.status, f.px.k
    T.truthy(inst.Set("rail.on", false))
    T.truthy(inst.Set("showLevel", true))
    local st = inst.Store()
    st.iconSize, st.leftX, st.rightY = stub.Secret(30), stub.Secret(4), stub.Secret(-3)
    st["level.x"], st["level.size"] = stub.Secret(2), stub.Secret(14)
    ns.Daylight.SetOwn("portraits.playerSize", 42)
    local side = math.floor(42 * k / REF + 0.5)
    local crown = math.max(1, math.floor(side / 2 * 0.52 * 28 / 20 + 0.5))
    local box = partOf(inst).Box()
    T.eq(select(2, s.icons.leader:GetPoint(1)), box, "the crown on the portrait")
    near(widthPx(s.icons.leader, f), crown, "the crown from the 42 px portrait", 1e-6)
    T.eq(select(2, f.level:GetPoint(1)), box, "the level on the portrait")
    T.eq(errors(), "", "the resize")

    ns.Daylight.SetOwn("portraits.player", false)
    local home = math.floor(28 * k / REF + 0.5)
    for _, key in ipairs({ "leader", "rest", "pvp" }) do
        T.eq(select(2, s.icons[key]:GetPoint(1)), f.frame, key .. " home")
        near(widthPx(s.icons[key], f), home, key .. " at the default Icon size", 1e-6)
    end
    T.truthy(f.level:GetNumPoints() > 0 and select(2, f.level:GetPoint(1)) ~= box, "the level home")
    T.eq(errors(), "", "going home")
    for _, key in ipairs({ "iconSize", "leftX", "rightY", "level.x", "level.size" }) do st[key] = nil end

    -- A secret settings container while the portrait goes away.

    ns.Daylight.SetOwn("portraits.player", true)
    T.eq(select(2, s.icons.leader:GetPoint(1)), box, "back on the portrait")
    local saved = ns.mod.db.instances
    ns.mod.db.instances = stub.Secret(saved)
    local ok, err = pcall(ns.Daylight.SetOwn, "portraits.player", false)
    ns.mod.db.instances = saved
    T.truthy(ok, tostring(err))
    T.eq(select(2, s.icons.leader:GetPoint(1)), f.frame, "the crown home with a secret container")
    T.eq(errors(), "")
end)

T.test("portraits review5 4: the settings store never indexes a secret container", function()
    local _, ns = load({ portraits = false })
    local saved = ns.mod.db.instances
    ns.mod.db.instances = stub.Secret(saved)
    local ok, a, b = pcall(ns.Layout.Store, "player")
    local okPeek, c = pcall(ns.Layout.Peek, "player")
    ns.mod.db.instances = saved
    T.truthy(ok and a == nil and b == nil, "Store: nil")
    T.truthy(okPeek and c == nil, "Peek: nil")
    local own = saved.player
    saved.player = stub.Secret(own)
    ok, a = pcall(ns.Layout.Store, "player")
    okPeek, c = pcall(ns.Layout.Peek, "player")
    saved.player = own
    T.truthy(ok and a == nil, "a secret instance store: nil")
    T.truthy(okPeek and c == nil, "Peek of a secret instance store: nil")
    T.eq(errors(), "")
end)

-- Medium. The module switches are read through ns.IsOn, so a secret module table is never
-- indexed, and buffs.swipe keeps reading a missing value as on.

T.test("portraits review5 switches: secret module tables read as off, and re-enabling PenUltimate UI starts Player", function()
    local _, ns = load({ portraits = false })
    local db = ns.mod.db
    local saved = {}
    for _, key in ipairs({ "meter", "threat", "chat", "plates", "buffs", "minimap" }) do
        saved[key] = db[key]
        db[key] = stub.Secret(saved[key] or {})
    end
    local ok, err = pcall(function()
        T.falsy(ns.Meter.Wanted(), "meter")
        T.falsy(ns.Threat.Wants(), "threat")
        T.falsy(ns.Plates.On(), "plates")
        ns.ChatPanel.Request()
        ns.Buffs.Apply()
        ns.Minimap.Apply()
        ns.Daylight.SetOwn("enabled", false)
        ns.Daylight.SetOwn("enabled", true)
    end)
    for key, v in pairs(saved) do db[key] = v end
    T.truthy(ok, tostring(err))
    T.eq(errors(), "", "nothing raised")
    T.truthy(ns.Player.Production.Frame().frame:IsShown(), "Player started again")
end)

T.test("portraits review5 switches: buffs.swipe reads missing, secret or malformed as on", function()
    local _, ns = load({ portraits = false })
    local b = ns.mod.db.buffs
    for _, case in ipairs({ { nil, true }, { true, true }, { false, false }, { 0, true }, { "no", true } }) do
        b.swipe = case[1]
        T.eq(ns.Switch("buffs.swipe", true), case[2], "swipe " .. tostring(case[1]))
    end
    b.swipe = stub.Secret(false)
    local ok, v = pcall(ns.Switch, "buffs.swipe", true)
    T.truthy(ok and v == true, "a secret swipe reads as on")
    b.swipe = nil
    T.eq(errors(), "")
end)

T.test("portraits review5 switches: no product switch predicate compares a module table's field", function()
    local found = {}
    local patterns = {
        "%.enabled%s*[~=]=%s*true", "get%(%s*\"[%w%.]+\"%s*%)%s*[~=]=%s*[tf][ra][ul]s?e",
        "ns%.Get%b()%s*[~=]=%s*false",
    }
    for _, file in ipairs(scan.productFiles()) do
        for i, line in ipairs(scan.file(file).lines) do
            local code = line:gsub("%-%-.*$", "")
            for _, p in ipairs(patterns) do
                if code:find(p) then found[#found + 1] = file .. ":" .. i .. ": " .. line end
            end
        end
    end
    T.eq(table.concat(found, "\n"), "", "switches compared")
end)

-- Medium. A status icon whose file the client refuses is hidden, the placement counts as not
-- done, and the next refresh places it, both ways.

T.test("portraits review5 icons: a refused crown file is placed again by the next refresh, both ways", function()
    local _, ns = load({ before = function() stub.units.player.leader = true end })
    local inst = ns.Player.Production
    local f = inst.Frame()
    local t, k = f.status.icons.leader, f.px.k
    local box = partOf(inst).Box()
    local function refuseOnce()
        local real = t.SetTexture
        t.SetTexture = function(self, ...)
            t.SetTexture = real
            return false
        end
    end
    local function expect(px, where, what)
        local file, ipx, canvas = ns.Media.Icon("leader", px)
        T.eq(t:GetTexture(), file, what .. ": the file for " .. px .. " px")
        local _, r = t:GetTexCoord()
        near(r, ipx / canvas, what .. ": its crop", 1e-9)
        T.eq(select(2, t:GetPoint(1)), where, what .. ": its place")
        T.truthy(t:IsShown(), what .. ": shown")
    end
    local side = math.floor(32 * k / REF + 0.5)
    local onIt, home = math.max(1, math.floor(side / 2 * 0.52 * 28 / 20 + 0.5)), math.floor(20 * k / REF + 0.5)

    refuseOnce()
    ns.Daylight.SetOwn("portraits.player", false)
    T.falsy(t:IsShown() and t:GetTexture() ~= ns.Media.Icon("leader", home), "no stale file shows")
    for i = 1, 3 do stub.FireEvent("UNIT_PORTRAIT_UPDATE", "player") end
    expect(home, f.frame, "home")

    refuseOnce()
    ns.Daylight.SetOwn("portraits.player", true)
    for i = 1, 3 do stub.FireEvent("UNIT_PORTRAIT_UPDATE", "player") end
    expect(onIt, box, "on the portrait")
    T.eq(errors(), "")
end)

-- Medium. A status placement that fails outside the portrait (the unit's own PvP event) is made
-- again by the next portrait refresh, as every placement shares one record of whether it ran
-- whole.

T.test("portraits review5 placement: a PvP placement raising on PLAYER_FLAGS_CHANGED is repaired by the next refresh", function()
    local _, ns = load({ before = function() stub.units.player.pvp = true end })
    local inst = ns.Player.Production
    local f = inst.Frame()
    local skull = f.status.icons.pvp
    local box = partOf(inst).Box()
    T.eq(select(2, skull:GetPoint(1)), box, "on the portrait")
    local real = skull.SetPoint
    skull.SetPoint = function() error("injected pvp SetPoint failure") end
    pcall(stub.FireEvent, "PLAYER_FLAGS_CHANGED", "player")
    skull.SetPoint = real
    errors()
    T.eq(skull:GetNumPoints(), 0, "left unplaced by the failure")
    stub.FireEvent("UNIT_PORTRAIT_UPDATE", "player")
    T.truthy(skull:GetNumPoints() > 0, "anchored again")
    T.eq(select(2, skull:GetPoint(1)), box, "on the portrait")
    T.truthy(inst.StatusWhole and inst.StatusWhole(), "whole")

    -- With the portrait off, its next refresh repairs a home placement too.

    ns.Daylight.SetOwn("portraits.player", false)
    skull.SetPoint = function() error("injected pvp SetPoint failure") end
    pcall(stub.FireEvent, "PLAYER_FLAGS_CHANGED", "player")
    skull.SetPoint = real
    errors()
    stub.FireEvent("UNIT_PORTRAIT_UPDATE", "player")
    T.eq(select(2, skull:GetPoint(1)), f.frame, "home again")
    T.eq(errors(), "")
end)

-- Medium. A portrait whose construction raised is finished later: housing, events and all.

T.test("portraits review5 build: a housing that raised while Player started is built by a later layout", function()
    local armed = true
    local _, ns = load({ portraits = false, beforePlayer = function(ns)
        local real = ns.Render.Housing
        ns.Render.Housing = function(frame, opts)
            if armed and opts and type(opts.id) == "string" and opts.id:find(":portrait", 1, true) then
                armed = false
                error("injected housing failure")
            end
            return real(frame, opts)
        end
    end })
    T.falsy(armed, "the housing raised")
    errors()
    local inst = ns.Player.Production
    T.truthy(inst.Frame().frame:IsShown(), "Player started")
    ns.Daylight.SetOwn("portraits.enabled", true)
    local box = partOf(inst).Box()
    T.truthy(box and box.housing, "the housing made")
    T.truthy(box:IsShown(), "drawn")
    local real, calls = ns.Render.HousingArt, 0
    ns.Render.HousingArt = function(...)
        calls = calls + 1
        return real(...)
    end
    stub.FireEvent("UNIT_PORTRAIT_UPDATE", "player")
    ns.Render.HousingArt = real
    T.eq(calls, 1, "the redraw events registered")
    T.eq(errors(), "")
end)

-- Medium. A snapshot read that raised keeps the last whole snapshot and is taken again by the
-- next refresh.

T.test("portraits review5 snapshot: a failed read is taken again by the next refresh", function()
    local _, ns = load()
    local inst = ns.Player.Production
    local box = partOf(inst).Box()
    local k = inst.Frame().px.k
    local take, get, armed = ns.Portrait.Take, ns.Get, false
    ns.Portrait.Take = function(...)
        ns.Portrait.Take = take
        armed = true
        return take(...)
    end
    ns.Get = function(key, ...)
        if armed and key == "portraits.playerSize" then
            armed = false
            error("injected snapshot read failure")
        end
        return get(key, ...)
    end
    ns.Daylight.SetOwn("portraits.playerSize", 70)
    ns.Get = get
    ns.Portrait.Take = take
    T.truthy(errors():find("injected snapshot read failure", 1, true), "reported")
    T.eq(ns.mod.db.portraits.playerSize, 70, "saved")
    stub.FireEvent("UNIT_PORTRAIT_UPDATE", "player")
    near(box:GetWidth() * k, math.floor(70 * k / REF + 0.5), "drawn at 70", 1e-6)
    T.eq(errors(), "")
end)

-- A mask add or remove that raises after the client made it is counted as made, so no mask is
-- worn twice or left off.

-- Makes t's method raise once after it ran.
local function raiseAfter(t, method, state)
    local real = t[method]
    t[method] = function(self, ...)
        local a, b = real(self, ...)
        if not state.raised then
            state.raised = true
            error("injected " .. method .. " after it ran")
        end
        return a, b
    end
end

T.test("portraits review5 masks: an add or remove that raises after it ran leaves every mask on once", function()
    for _, method in ipairs({ "AddMaskTexture", "RemoveMaskTexture" }) do
        for _, layer in ipairs({ "art", "well" }) do
            local what = method .. " on the " .. layer
            local _, ns = load()
            local box = partOf(ns.Player.Production).Box()
            local h = box.housing
            local state = {}
            raiseAfter(h[layer], method, state)
            ns.Daylight.SetOwn("portraits.enabled", false)
            ns.Daylight.SetOwn("portraits.enabled", true)
            T.truthy(state.raised, what .. ": raised")
            errors()
            for i = 1, 3 do stub.FireEvent("UNIT_PORTRAIT_UPDATE", "player") end
            wearsBoth(h, h.art, what .. ": the art")
            wearsBoth(h, h.well, what .. ": the well")
            ns.Daylight.SetOwn("portraits.enabled", false)
            T.eq(h.art:GetNumMaskTextures(), 0, what .. ": the art bare while away")
            T.eq(h.well:GetNumMaskTextures(), 0, what .. ": the well bare while away")
            ns.Daylight.SetOwn("portraits.enabled", true)
            wearsBoth(h, h.art, what .. ", off and on: the art")
            wearsBoth(h, h.well, what .. ", off and on: the well")
            T.eq(errors(), "", what)
        end
    end

    -- The first install: the art's first add runs, then raises.

    local _, ns = load({ portraits = false })
    local box = partOf(ns.Player.Production).Box()
    local make, state = box.CreateTexture, {}
    box.CreateTexture = function(self, name, at, ...)
        local t = make(self, name, at, ...)
        if at == "ARTWORK" and not state.armed then
            state.armed = true
            raiseAfter(t, "AddMaskTexture", state)
        end
        return t
    end
    ns.Daylight.SetOwn("portraits.enabled", true)
    T.truthy(state.raised, "first install: raised")
    errors()
    local h = box.housing
    for i = 1, 3 do stub.FireEvent("UNIT_PORTRAIT_UPDATE", "player") end
    wearsBoth(h, h.art, "first install: the art")
    wearsBoth(h, h.well, "first install: the well")
    T.eq(errors(), "")
end)

-- Owner ruling (2026-12-17): Icon size multiplies the icons on a portrait too, as Daylight UI's
-- per-icon sizes multiply its ring sizes (UF.LayoutStatus); the default 20 is 1.0.

local SHARE = { leader = 0.52, rest = 0.48, pvp = 0.66, combat = 0.48 }

T.test("portraits review5 ruling: Icon size scales the icons on the portrait, 20 leaving them as before", function()
    local _, ns = load({ before = function()
        stub.units.player.pvp, stub.units.player.leader = true, true
        stub.resting = true
    end })
    local inst = ns.Player.Production
    local f = inst.Frame()
    local s, k = f.status, f.px.k
    local box = partOf(inst).Box()
    for _, size in ipairs({ 32, 64 }) do
        ns.Daylight.SetOwn("portraits.playerSize", size)
        local side = math.floor(size * k / REF + 0.5)
        for _, icon in ipairs({ 20, 10, 40 }) do
            T.truthy(inst.Set("iconSize", icon))
            local scale = icon / 20
            for _, key in ipairs({ "leader", "rest", "pvp" }) do
                T.eq(select(2, s.icons[key]:GetPoint(1)), box, key .. " on the portrait")
                local want = math.max(1, math.floor(side / 2 * SHARE[key] * scale + 0.5))
                near(widthPx(s.icons[key], f), want, size .. " px, Icon size " .. icon .. ": " .. key, 1e-6)
            end
            stub.EnterCombat()
            near(widthPx(s.icons.combat, f), math.max(1, math.floor(side / 2 * SHARE.combat * scale + 0.5)),
                size .. " px, Icon size " .. icon .. ": combat", 1e-6)
            stub.LeaveCombat()
        end
    end

    -- At the default the 32 px portrait keeps the sizes D12 set: half side times the share.

    T.truthy(inst.Set("iconSize", 20))
    ns.Daylight.SetOwn("portraits.playerSize", 32)
    local side = math.floor(32 * k / REF + 0.5)
    near(widthPx(s.icons.pvp, f), math.floor(side / 2 * 0.66 + 0.5), "the default PvP flag", 1e-6)

    -- Home, Icon size sets the side itself, as before.

    T.truthy(inst.Set("iconSize", 30))
    ns.Daylight.SetOwn("portraits.player", false)
    near(widthPx(s.icons.leader, f), math.floor(30 * k / REF + 0.5), "home at Icon size 30", 1e-6)
    T.eq(errors(), "")
end)

-- Owner ruling (2026-12-17): the floating level's text grows and shrinks with the portrait, as
-- Daylight UI sizes its level digits (UF.LayoutStatus textPx: max(8, round(R * 0.38))); off the
-- portrait it takes its own text size again.

T.test("portraits review5 ruling: the floating level's text scales with the portrait and returns home", function()
    local _, ns = load()
    local inst = ns.Player.Production
    local f = inst.Frame()
    local k = f.px.k
    T.truthy(inst.Set("rail.on", false))
    T.truthy(inst.Set("showLevel", true))
    local box = partOf(inst).Box()
    local function px()
        local _, size = f.level:GetFont()
        return size / ns.Geometry.Px(f.level, 1)
    end
    local floorPx = math.floor(8 * k / REF + 0.5)
    local seen = {}
    for _, size in ipairs({ 24, 32, 64, 96 }) do
        ns.Daylight.SetOwn("portraits.playerSize", size)
        T.eq(select(2, f.level:GetPoint(1)), box, size .. ": on the portrait")
        local side = math.floor(size * k / REF + 0.5)
        local want = math.max(floorPx, math.floor(side / 2 * 0.38 + 0.5))
        near(px(), want, size .. " px portrait: level text", 1e-6)
        seen[size] = want
    end
    T.truthy(seen[64] > seen[32], "grows with the portrait")
    T.truthy(seen[24] <= seen[32], "shrinks with it, to its floor")
    local st = inst.Store()
    local own = (st["level.size"] > 0 and st["level.size"] or st["amount.size"]) * k
    ns.Daylight.SetOwn("portraits.player", false)
    T.truthy(select(2, f.level:GetPoint(1)) ~= box, "home")
    near(px(), own, "its own text size at home", 1e-6)
    ns.Daylight.SetOwn("portraits.player", true)
    near(px(), seen[96], "back on the portrait", 1e-6)
    ns.Daylight.SetOwn("portraits.enabled", false)
    near(px(), own, "portraits off: its own text size", 1e-6)
    T.eq(errors(), "")
end)
