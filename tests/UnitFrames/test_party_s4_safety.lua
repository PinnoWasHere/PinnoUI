local stub = require("stub")
local W = require("party_world")

-- Restrict fault injection to the game's two calls and always restore them.
local function inject(add, remove, run)
    local a, r = C_UnitAuras.AddPrivateAuraAnchor, C_UnitAuras.RemovePrivateAuraAnchor
    C_UnitAuras.AddPrivateAuraAnchor = add
    C_UnitAuras.RemovePrivateAuraAnchor = remove
    local ok, problem = pcall(run)
    C_UnitAuras.AddPrivateAuraAnchor = a
    C_UnitAuras.RemovePrivateAuraAnchor = r
    assert(ok, problem)
end

local function count(tile, n, unit)
    local found = W.Private(tile.Frame().frame)
    T.eq(T.count(found), n, "registered private icons")
    for _, a in pairs(found) do
        T.eq(a.unitToken, unit)
        T.truthy(a.parent:IsVisible())
    end
    return found
end

for _, kind in ipairs({ "PvPMatch", "Encounter", "Map", "ChallengeMode" }) do
    T.test("party S4: reload during " .. kind .. " defers the first private anchors", function()
        local _, first = W.Load()
        local h = first.Party.Header()
        T.eq(T.count(W.Private(h)), 4)
        stub.FireEvent("PLAYER_LOGOUT")
        T.eq(T.count(W.Private(h)), 0, "release before the pin resets its registry")
        -- Restore the saved switch without sending a post-login setting change.
        local add, blocked = C_UnitAuras.AddPrivateAuraAnchor, 0
        local function record(a)
            local id = add(a)
            local header = _G.PenUltimateUIPartyHeader
            if header and stub.AurasRestricted() and W.Private(header)[id] then blocked = blocked + 1 end
            return id
        end
        inject(record, C_UnitAuras.RemovePrivateAuraAnchor, function()
            local _, ns = W.Load({ on = false, saved = _G.DaylightUIDB, restriction = kind })
            local P = ns.Party
            T.truthy(P.StoodIn())
            T.eq(blocked, 0, "private adds under " .. kind .. " at load")
            T.eq(T.count(W.Private(P.Header())), 0)
            T.eq(ns.PlayerAuras.Waiting(), 2 + (ns.Player.Boss and ns.Boss.COUNT or 0), "one queued sync per member, and per boss frame")
            stub.SetRestriction(kind, false)
            T.eq(ns.PlayerAuras.Waiting(), 0)
            count(P.Tile(1), 2, "party1")
            count(P.Tile(2), 2, "party2")
            T.eq(stub.lockErrors, 0)
            W.Clean()
        end)
    end)
end

T.test("party S4: neither half of an incomplete API is enough to start, other party art still works", function()
    local _, ns = W.Load({ on = false })
    local P, called = ns.Party, 0
    local function attempt() called = called + 1 end
    inject(attempt, nil, function() ns.Daylight.SetOwn("party.enabled", true) end)
    inject(nil, attempt, P.Apply)
    T.eq(called, 0)
    T.truthy(P.StoodIn())
    local tile = P.Tile(1)
    count(tile, 0)
    T.eq(stub.Text(tile.Frame().text.percent), "86%")
    local s = ns.PlayerAuras.For(tile.key, tile.unit, "party").Set()
    T.truthy(s.buff:IsVisible() and s.debuff:IsVisible() and s.dispel.container:IsVisible())
    P.Apply()
    count(tile, 2, "party1")
    W.Clean()
end)

for _, fault in ipairs({ "nil", "secret", "error" }) do
    T.test("party S4: " .. fault .. " on the second add rolls back the first ID and leaves the other member intact", function()
        local _, ns = W.Load({ on = false })
        local P, add, attempts = ns.Party, C_UnitAuras.AddPrivateAuraAnchor, 0
        local function refuse(a)
            if a.unitToken == "party1" and a.auraIndex == 2 then
                attempts = attempts + 1
                if fault == "error" then error("refused private anchor") end
                if fault == "secret" then return stub.Secret(99) end
                return nil
            end
            return add(a)
        end
        inject(refuse, C_UnitAuras.RemovePrivateAuraAnchor, function()
            ns.Daylight.SetOwn("party.enabled", true)
            T.truthy(attempts > 0, "second slot requested")
            T.truthy(P.StoodIn())
            count(P.Tile(1), 0)
            count(P.Tile(2), 2, "party2")
        end)
        stub.FireEvent("GROUP_ROSTER_UPDATE")
        count(P.Tile(1), 2, "party1")
        count(P.Tile(2), 2, "party2")
        for _, err in ipairs(stub.errors) do
            T.truthy(fault == "error" and err:find("refused private anchor", 1, true), err)
        end
    end)
end

T.test("party S4: a refused removal hides the old slot, blocks stacking and retains the ID for retry", function()
    local _, ns = W.Load()
    stub.RunTimers()
    local tile = ns.Party.Tile(1)
    local id, a = next(count(tile, 2, "party1"))
    local remove = C_UnitAuras.RemovePrivateAuraAnchor
    local function refuse(key)
        if key == id then error("refused private removal") end
        return remove(key)
    end
    inject(C_UnitAuras.AddPrivateAuraAnchor, refuse, function()
        W.Assign(tile.opts.button, "party2")
        T.eq(stub.privateAnchors[id], a)
        T.falsy(a.parent:IsVisible(), "previous member is still visible")
        T.eq(T.count(W.Private(tile.Frame().frame)), 1, "no new registration over a refused release")
    end)
    stub.RunTimers()
    T.isnil(stub.privateAnchors[id])
    count(tile, 2, "party2")
    for _, err in ipairs(stub.errors) do T.truthy(err:find("refused private removal", 1, true), err) end
end)

T.test("party S4: a refused rollback retries until released and waits through overlapping locks", function()
    local _, ns = W.Load()
    stub.RunTimers()
    local P, tile = ns.Party, ns.Party.Tile(1)
    local add, remove = C_UnitAuras.AddPrivateAuraAnchor, C_UnitAuras.RemovePrivateAuraAnchor
    local id, attempts = nil, 0
    local function partial(a)
        if a.unitToken ~= "party1" then return add(a) end
        if a.auraIndex == 2 then return nil end
        id = add(a)
        return id
    end
    local function refuse(key)
        if key ~= id then return remove(key) end
        attempts = attempts + 1
        error("refused rollback")
    end
    inject(partial, refuse, function()
        P.Set("private.size", 24)
        T.truthy(id and attempts > 0)
        local initial = attempts
        for i = 1, 3 do
            stub.RunTimersOnce()
            T.eq(attempts, initial + i, "one rollback retry per timer round")
            T.eq(T.count(W.Private(tile.Frame().frame)), 1)
            T.falsy(stub.privateAnchors[id].parent:IsVisible())
        end
        stub.EnterCombat()
        stub.SetRestriction("Encounter", true)
        stub.RunTimers()
        stub.LeaveCombat()
        stub.RunTimers()
        T.eq(attempts, initial + 3, "no retry until both locks lift")
    end)
    stub.SetRestriction("Encounter", false)
    T.isnil(stub.privateAnchors[id])
    count(tile, 2, "party1")
    T.eq(stub.lockErrors, 0)
    for _, err in ipairs(stub.errors) do T.truthy(err:find("refused rollback", 1, true), err) end
end)

T.test("party S4: an unreadable or non-party assignment cannot become an anchor token", function()
    local _, ns = W.Load()
    local tile = ns.Party.Tile(1)
    count(tile, 2, "party1")
    for _, unit in ipairs({ stub.Secret("party3"), "raid1", "target", "party5" }) do
        W.Assign(tile.opts.button, unit)
        count(tile, 0)
        W.Assign(tile.opts.button, "party1")
        count(tile, 2, "party1")
    end
    W.Clean()
end)

T.test("party S4: no call through either API during lockdown or stale addition after a pending switch-off", function()
    local _, ns = W.Load()
    local P, h = ns.Party, ns.Party.Header()
    count(P.Tile(1), 2, "party1")
    local add, remove = C_UnitAuras.AddPrivateAuraAnchor, C_UnitAuras.RemovePrivateAuraAnchor
    local blocked, added = 0, 0
    local function record(a)
        if stub.AurasRestricted() then blocked = blocked + 1 end
        if a.unitToken == "party3" then added = added + 1 end
        return add(a)
    end
    local function release(id)
        if stub.AurasRestricted() then blocked = blocked + 1 end
        return remove(id)
    end
    inject(record, release, function()
        stub.units.party3 = W.Member("Join", "SHAMAN", 71)
        stub.EnterCombat()
        for i = 1, 4 do
            W.Assign(h:GetAttribute("child1"), nil)
            W.Assign(h:GetAttribute("child1"), "party3")
        end
        ns.Daylight.SetOwn("party.enabled", false)
        -- The pin saves immediately but delivers OnSettingChanged after combat.
        T.falsy(ns.Get("party.enabled"))
        T.truthy(P.StoodIn())
        stub.LeaveCombat()
    end)
    T.eq(blocked, 0)
    T.eq(added, 0)
    T.eq(T.count(W.Private(h)), 0)
    T.eq(ns.PlayerAuras.Waiting(), 0)
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)

T.test("party S4: a departed slot still needs cleanup if a layout and then shutdown are queued", function()
    local _, ns = W.Load()
    local P, h = ns.Party, ns.Party.Header()
    count(P.Tile(1), 2, "party1")
    stub.EnterCombat()
    W.Assign(h:GetAttribute("child1"), nil)
    P.Set("private.size", 24)
    T.truthy(P.Pending())
    ns.Daylight.SetOwn("party.enabled", false)
    stub.LeaveCombat()
    T.eq(T.count(W.Private(h)), 0, "unassigned slot leaked IDs")
    W.Clean()
end)

T.test("party S4: a failed release at shutdown is retried even while the switch stays off", function()
    local _, ns = W.Load()
    stub.RunTimers()
    stub.timeTimers = true
    local P, h = ns.Party, ns.Party.Header()
    local id, a = next(count(P.Tile(1), 2, "party1"))
    local remove, attempts = C_UnitAuras.RemovePrivateAuraAnchor, 0
    local function refuse(key)
        if key == id then
            attempts = attempts + 1
            if attempts == 1 then error("refused at shutdown") end
        end
        return remove(key)
    end
    inject(C_UnitAuras.AddPrivateAuraAnchor, refuse, function()
        ns.Daylight.SetOwn("party.enabled", false)
        T.falsy(P.StoodIn())
        stub.RunTimers()
        T.eq(T.count(W.Private(h)), 1)
        T.falsy(a.parent:IsVisible())
        stub.Advance(1)
        stub.RunTimers()
        T.eq(T.count(W.Private(h)), 0, "abandoned IDs after a refused removal")
        T.eq(attempts, 2)
        T.falsy(P.StoodIn())
        T.falsy(ns.Get("party.enabled"))
    end)
    for _, err in ipairs(stub.errors) do T.truthy(err:find("refused at shutdown", 1, true), err) end
end)
