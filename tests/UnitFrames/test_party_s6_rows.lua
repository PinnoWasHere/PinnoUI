local stub = require("stub")
local W = require("party_world")

local function rows(ns, tile)
    return ns.PlayerAuras.For(tile.key, tile.unit, "party").Set()
end

local function position(ns, tile, kind)
    local s = rows(ns, tile)
    local row = kind == "private" and s.private.slots[1] or s[kind]
    local _, host, edge, x, y = row:GetPoint()
    local k = row:GetScale() * ns.Player.REF
    return { host = host, edge = edge, x = x * k, y = y * k }
end

T.test("party S6: private parents and Shadow Bolt draw above every aggro stroke", function()
    local DUI, ns = W.Load()
    local P = ns.Party
    stub.units.party1.threat = 3
    stub.FireEvent("UNIT_THREAT_SITUATION_UPDATE", "party1")
    local function check(tile, sample)
        local f, p = tile.Frame(), rows(ns, tile).private
        local line = f.aggro.layer
        T.truthy(line:IsVisible())
        if sample then
            T.truthy(p.slots[1].sample:IsVisible())
            T.eq(p.slots[1].sample:GetParent(), p.slots[1])
        else
            for _, a in pairs(W.Private(f.frame)) do T.eq(a.parent, p.slots[a.auraIndex]) end
        end
        -- Sweep the actual painter without rebuilding all the header buttons
        -- for every pair. Layer order covers even a fully overlapping icon.
        local st = { ["aggro.alpha"] = 1, ["aggro.color"] = { 1, 0, 0 } }
        for size = 0, P.SETTINGS["aggro.size"].hi do
            for offset = 0, P.SETTINGS["aggro.offset"].hi do
                st["aggro.size"], st["aggro.offset"] = size, offset
                tile.description.aggro(f, st)
                for _, slot in ipairs(p.slots) do
                    T.eq(slot:GetFrameStrata(), line:GetFrameStrata())
                    T.truthy(slot:GetFrameLevel() > line:GetFrameLevel(), "private below aggro")
                end
            end
        end
    end
    check(P.Tile(1))
    DUI.SetTestMode(true)
    for _, fill in ipairs({ "left", "right" }) do
        P.Set("fillFrom", fill)
        for _, slope in ipairs({ "top", "bottom" }) do
            P.Set("lean", slope)
            check(P.Sample(1), true)
        end
    end
    W.Clean()
end)

T.test("party S6: a restricted name update defers movement of visible private anchors", function()
    local _, ns = W.Load()
    local tile, u = ns.Party.Tile(1), stub.units.party1
    local f, p = tile.Frame(), rows(ns, tile).private
    local ids = W.Private(f.frame)
    local function center()
        local pos = position(ns, tile, "private")
        T.eq(pos.host, f.rail.frame)
        return pos.host:GetWidth() * ns.Player.REF + pos.x
    end
    local x = center()
    stub.EnterCombat()
    u.name = stub.Secret("A name the addon cannot measure")
    stub.FireEvent("UNIT_NAME_UPDATE", "party1")
    T.truthy(issecretvalue(f.rail.name:GetText()), "update the label now")
    T.near(center(), x, 1e-6, "private center in combat")
    T.truthy(p.host:IsVisible())
    stub.SetRestriction("Encounter", true)
    stub.LeaveCombat()
    u.name = "Moonlitbrook"
    stub.FireEvent("UNIT_NAME_UPDATE", "party1")
    T.near(center(), x, 1e-6, "private center until both locks lift")
    stub.SetRestriction("Encounter", false)
    T.truthy(center() > x, "latest width after release")
    local latest = center()
    stub.FireEvent("UNIT_NAME_UPDATE", "party1")
    T.near(center(), latest)
    for id, a in pairs(ids) do T.eq(stub.privateAnchors[id], a) end
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)

T.test("party S6: the actual live private anchors and Shadow Bolt occupy the open rail beside the name", function()
    local DUI, ns = W.Load()
    local P = ns.Party
    local function check(tile, sample)
        local f, s = tile.Frame(), rows(ns, tile)
        local r = position(ns, tile, "private")
        T.eq(r.host, f.rail.frame, "do not reserve nine debuff slots")
        T.eq(r.edge, "TOPRIGHT")
        local half = s.private.slots[1]:GetWidth() * ns.Player.REF / 2
        T.near(r.x - half, 6)
        local tag = ns.Style.PARTY.rail.h
        T.near(r.y, -tag / 2)
        T.truthy(-r.y >= half and -r.y + half <= tag)
        local nextX = select(4, s.private.slots[2]:GetPoint()) * ns.Player.REF
        T.truthy(f.railBox.r + nextX + half < f.px.W + 8, "both slots clear the buff row")
        if sample then
            T.truthy(s.private.slots[1].sample:IsVisible())
        else
            local live = W.Private(f.frame)
            T.eq(T.count(live), 2)
            for _, a in pairs(live) do
                T.eq(a.parent, s.private.slots[a.auraIndex])
                T.eq(a.unitToken, tile.unit)
            end
            for _, group in pairs(s.debuff.container.__groups) do T.eq(group.max, 3, "keep all three groups") end
        end
    end
    local tile = P.Tile(1)
    check(tile)
    local ids = W.Private(tile.Frame().frame)
    stub.EnterCombat()
    stub.units.party1.name = stub.Secret("An unmeasurable name")
    stub.FireEvent("UNIT_NAME_UPDATE", "party1")
    check(tile)
    for id, a in pairs(ids) do T.eq(stub.privateAnchors[id], a) end
    stub.LeaveCombat()
    DUI.SetTestMode(true)
    check(P.Sample(1), true)
    T.isnil(ns.Layout.Peek("party"))
    W.Clean()
end)

T.test("party S6: moving any row leaves the others in place, including scaled holders and private IDs", function()
    local DUI, ns = W.Load()
    local P, tile = ns.Party, ns.Party.Tile(1)
    P.Set("height", 16)
    P.Set("railHeight", 10)
    P.Set("private.anchor", "tile")
    P.Set("private.size", 10)
    P.Set("auras.join", "stack")
    local ids = W.Private(tile.Frame().frame)
    local kinds = { "buff", "debuff", "private" }
    DUI.SetTestMode(true)
    local preview = P.Sample(1)
    T.eq(rows(ns, tile).buff:GetScale(), 1, "a tile row draws at its set size")
    T.truthy(P.Set("buff.anchor", "name"))
    T.eq(rows(ns, tile).buff:GetScale(), 1, "a rail row draws at its set size too (D14)")
    P.Set("buff.anchor", nil)
    for _, anchor in ipairs({ "tile", "name" }) do
        for _, kind in ipairs(kinds) do T.truthy(P.Set(kind .. ".anchor", anchor)) end
        for i, kind in ipairs(kinds) do
            local before = {}
            for _, k in ipairs(kinds) do before[k] = position(ns, tile, k) end
            T.truthy(P.Set(kind .. ".x", -13 * i))
            T.truthy(P.Set(kind .. ".y", 9 * i))
            for _, k in ipairs(kinds) do
                local live, test = position(ns, tile, k), position(ns, preview, k)
                T.eq(live.host, anchor == "name" and tile.Frame().rail.frame or tile.Frame().frame)
                T.eq(test.host, anchor == "name" and preview.Frame().rail.frame or preview.Frame().frame)
                T.eq(live.edge, "TOPRIGHT")
                T.near(live.x, before[k].x - (kind == k and 13 * i or 0))
                T.near(live.y, before[k].y + (kind == k and 9 * i or 0))
                T.near(test.x, live.x)
                T.near(test.y, live.y)
            end
            P.Set(kind .. ".x", nil)
            P.Set(kind .. ".y", nil)
        end
    end
    for id, a in pairs(ids) do T.eq(stub.privateAnchors[id], a, "placement alone keeps anchors") end
    DUI.SetTestMode(false)
    W.Clean()
end)

T.test("party S6: rail anchors follow name changes, slot swaps and deferred edits without reading live icons", function()
    local _, ns = W.Load()
    local P, tile = ns.Party, ns.Party.Tile(1)
    local f = tile.Frame()
    P.Set("private.anchor", "tile")
    T.truthy(P.Set("buff.anchor", "name"))
    T.truthy(P.Set("debuff.anchor", "name"))
    local first = f.railBox.r
    local s = rows(ns, tile)
    local b, d = s.buff, s.debuff
    T.eq(select(2, b:GetPoint()), f.rail.frame)
    T.eq(select(2, d:GetPoint()), f.rail.frame)
    T.truthy(position(ns, tile, "debuff").x > position(ns, tile, "buff").x, "shared tab clears buffs")
    stub.EnterCombat()
    stub.units.party2.name = "Moonlitbrook"
    W.Assign(tile.opts.button, "party2")
    T.truthy(f.railBox.r > first)
    T.eq(select(2, b:GetPoint()), f.rail.frame)
    T.eq(b.container:GetUnit(), "party2")
    P.Set("debuff.anchor", "tile")
    P.Set("debuff.x", -12)
    P.Set("debuff.x", 19)
    T.eq(select(2, d:GetPoint()), f.rail.frame)
    stub.LeaveCombat()
    T.eq(s.debuff, d)
    T.eq(select(2, d:GetPoint()), f.frame)
    T.near(position(ns, tile, "debuff").x, 8 + 19)
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)

T.test("party S6: the shortest member draws all eight row anchor combinations at full capacity and set size (D14)", function()
    local DUI, ns = W.Load()
    local P, ref = ns.Party, ns.Player.REF
    for _, k in ipairs({ "width", "height", "railHeight", "stripHeight", "stripGap" }) do
        P.Set(k, P.SETTINGS[k].lo)
    end
    local kinds = { "buff", "debuff", "private" }
    for _, k in ipairs(kinds) do
        P.Set(k .. ".count", P.SETTINGS[k .. ".count"].hi)
        P.Set(k .. ".size", P.SETTINGS[k .. ".size"].hi)
    end
    stub.units.party1.name = stub.Secret("Unavailable")
    stub.FireEvent("UNIT_NAME_UPDATE", "party1")
    DUI.SetTestMode(true)
    local function check(tile, anchors)
        local f, s = tile.Frame(), rows(ns, tile)
        for _, k in ipairs(kinds) do
            local host = anchors[k] == "name" and f.rail.frame or f.frame
            T.eq(position(ns, tile, k).host, host, k .. " uses the requested anchor")
        end
        for _, kind in ipairs({ "buff", "debuff" }) do
            local r, pos = s.plan[kind], position(ns, tile, kind)
            T.eq(s[kind]:GetScale(), 1, kind .. " at its set size")
            if r.name then
                -- A rail row taller than the rail is centered on it, overhanging both ends.
                local k = ref
                local top = -pos.y - r.rise * k
                T.near(top + r.height * k / 2, (f.railBox.b - f.railBox.t) / 2, 1e-5, kind .. " centered on the rail")
            end
        end
        for i = 1, 4 do
            local slot = s.private.slots[i]
            T.near(slot:GetWidth() * ref, P.SETTINGS["private.size"].hi, 1e-5, "private icon at its set size")
        end
    end
    for _, grow in ipairs({ "left", "right" }) do
        for _, k in ipairs(kinds) do P.Set(k .. ".grow", grow) end
        for mask = 0, 7 do
            local anchors = {}
            for i, k in ipairs(kinds) do
                anchors[k] = math.floor(mask / 2 ^ (i - 1)) % 2 == 0 and "tile" or "name"
                T.truthy(P.Set(k .. ".anchor", anchors[k]))
            end
            check(P.Tile(1), anchors)
            check(P.Sample(1), anchors)
        end
    end
    W.Clean()
end)
