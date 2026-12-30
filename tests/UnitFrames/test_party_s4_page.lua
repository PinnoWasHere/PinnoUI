local stub = require("stub")
local W = require("party_world")

local function rows(ns, tile)
    return ns.PlayerAuras.For(tile.key, tile.unit, tile.description.auraRules).Set()
end

T.test("party S4: every private control edits and resets only Party, and count steps in whole slots", function()
    local _, ns = W.Load({ on = false })
    local P = ns.Party
    ns.Workspace.Open("party")
    local win, controls = ns.Workspace.Window(), {}
    for _, tab in ipairs(T.sections(win)) do
        tab:GetScript("OnClick")(tab)
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if c and c.o.key then controls[c.o.key] = c.o end
            end
        end
    end
    T.isnil(ns.Layout.Peek("party"))
    local function edit(key, v, expected)
        key = "private." .. key
        local o = controls[key]
        T.truthy(o and o.reset, "missing " .. key)
        T.truthy(o.reset.isDefault())
        o.set(v)
        T.falsy(o.reset.isDefault())
        T.deq(P.Settings()[key], expected or v)
        o.reset.run()
        T.truthy(o.reset.isDefault())
        T.isnil(ns.Layout.Peek("party")[key])
    end
    edit("count", 3)
    T.eq(controls["private.count"].step, 1)
    edit("size", 24)
    edit("side", "left")
    edit("grow", "left")
    edit("spacing", 7)
    edit("gap", 11)
    edit("alpha", 54, 0.54)
    edit("color", { 0.7, 0.2, 0.3 })
    edit("wellAlpha", 43, 0.43)
    edit("sampleColor", { 0.7, 0.8, 0.9 })
    T.falsy(P.Set("private.count", stub.Secret(1)))
    T.falsy(P.Set("private.size", 0 / 0))
    T.falsy(P.Set("private.color", { 0.5, stub.Secret(0.2), 0.9 }))
    T.falsy(P.Set("private.side", "top"))
    T.truthy(P.Set("private.count", 2.9))
    T.eq(P.Settings()["private.count"], 2)
    P.Set("private.count", 50)
    T.eq(P.Settings()["private.count"], 4)
    P.Set("private.count", -3)
    T.eq(P.Settings()["private.count"], 0)
    T.isnil(P.Header())
    T.isnil(ns.Layout.Peek("player"))
    T.isnil(ns.Layout.Peek("target"))
    ns.Workspace.Close()
    W.Clean()
end)

-- Compare the actual slot and public holder anchors in the tile's units.
-- Debuffs can fill all three groups, including when they grow toward the tile.
local function geometry(ns, tile)
    local st, s, ref = ns.Party.Settings(), rows(ns, tile), ns.Player.REF
    local side = st["private.side"] == "debuff" and st["debuff.side"] or st["private.side"]
    local right, n = side == "right", st["private.count"]
    local outward = (st["private.grow"] == "right") == right
    -- The set size is drawn, overhanging a short member (D14).
    local size = st["private.size"] / ref
    local got = {}
    for _, a in pairs(W.Private(tile.Frame().frame)) do got[a.auraIndex] = a.parent end
    T.eq(T.count(got), n, "live slots")
    for i, f in ipairs(got) do
        local pt, base, edge, x, y = f:GetPoint()
        T.eq(pt, "CENTER")
        T.eq(base, tile.Frame().frame)
        T.eq(edge, right and "TOPRIGHT" or "TOPLEFT")
        T.near(f:GetWidth(), size)
        T.near(f:GetHeight(), size)
        local reach, beside = ns.Portrait.Reach("party")
        local start = beside == side and reach / ref or 0       -- the badge on that side
        for _, kind in ipairs({ "buff", "debuff" }) do
            if st[kind .. ".count"] > 0 and st[kind .. ".side"] == side then
                local row = s[kind]
                local point, _, _, dx, dy = row:GetPoint()
                local scale = row:GetScale()
                local l = row.container.__groups[kind == "buff" and "buffs" or "mine"].layout
                local top = dy * scale
                local bottom = top - l.elementHeight * scale
                local paper = ns.PlayerAuras.MemberPaper(st, kind)
                local rise = paper and 0 or (kind == "buff" and 9 or 12) * 0.6 * scale
                local tag = paper and ns.AuraPaper.Drop(paper, l.elementWidth) * scale or 0     -- the time tag under the icons
                if bottom - tag < y + size / 2 and top + rise > y - size / 2 then
                    local count = st[kind .. ".count"] * (kind == "buff" and 1 or 3)
                    local span = count * l.elementWidth + (count - 1) * l.elementSpacing
                    local far = (right and dx or -dx) + ((point == "TOPLEFT") == right and span or 0)
                    start = math.max(start, far * scale)
                end
                if kind == "debuff" then
                    T.near(y, (top + bottom) / 2, 1e-6, "line up with debuffs")
                end
            end
        end
        local offset = (outward and i - 1 or n - i) * (size + st["private.spacing"] / ref)
        T.near((right and x or -x) - size / 2, start + st["private.gap"] / ref + offset, 1e-6, "clear reserved rows")
    end
end

T.test("party S4: private icons draw at their set size after the entire debuff row on either side, even at zero member spacing", function()
    local _, ns = W.Load()
    local P = ns.Party
    local function check() geometry(ns, P.Tile(1)) end
    T.eq(P.Settings()["private.side"], "debuff")
    P.Set("private.anchor", "tile")
    check()
    P.Set("debuff.grow", "left")
    P.Set("private.count", 4)
    P.Set("private.spacing", 9)
    check()
    P.Set("debuff.side", "left")
    P.Set("private.grow", "left")
    check()
    P.Set("buff.side", "left")
    P.Set("debuff.grow", "right")
    P.Set("buff.count", 10)
    P.Set("buff.size", 32)
    P.Set("height", 16)
    P.Set("railHeight", 10)
    P.Set("stripGap", 0)
    P.Set("stripHeight", 2)
    P.Set("spacing", 0)
    P.Set("private.size", 32)
    check()
    P.Set("private.side", "right")
    P.Set("private.gap", 12)
    check()
    P.Set("debuff.count", 0)
    P.Set("private.side", nil)
    check()
    P.Set("buff.count", 0)
    check()
    W.Clean()
end)

T.test("party S4: live slot opacity inherits range once and the optional well is independently tinted", function()
    local _, ns = W.Load()
    local P, tile = ns.Party, ns.Party.Tile(1)
    local slots = rows(ns, tile).private.slots
    T.isnil(slots[1].well)
    T.isnil(slots[1].sample)
    local color = { 0.15, 0.42, 0.35 }
    P.Set("private.alpha", 0.6)
    P.Set("private.color", color)
    P.Set("private.wellAlpha", 0.4)
    stub.units.party1.inRange = stub.Secret(false)
    tile.Range()
    for _, a in pairs(W.Private(tile.Frame().frame)) do
        local slot = slots[a.auraIndex]
        T.eq(slot, a.parent)
        T.truthy(slot.well:IsVisible())
        T.rgb({ slot.well:GetVertexColor() }, color)
        T.near(select(4, slot.well:GetVertexColor()), 0.4)
        T.near(stub.Plain(slot:GetEffectiveAlpha()), 0.6 * 0.45)
    end
    P.Set("private.wellAlpha", 0)
    T.falsy(slots[1].well:IsVisible())
    P.Set("private.alpha", 0)
    T.near(stub.Plain(slots[1]:GetEffectiveAlpha()), 0)
    P.Set("private.count", 1)
    T.falsy(slots[2]:IsVisible())
    P.Set("private.count", 2)
    T.eq(rows(ns, tile).private.slots[2], slots[2], "reuse slots")
    W.Clean()
end)

T.test("party S4: solo preview shows a plain tinted icon on Ironfell, with no game registrations", function()
    local DUI, ns = W.Load({ solo = true })
    local P, seq = ns.Party, stub.privateAnchorSeq
    DUI.SetTestMode(true)
    local tile = P.Sample(1)
    T.eq(stub.Text(tile.Frame().rail.name), W.Named("Ironfell Stonehand"))
    local s = rows(ns, tile)
    T.truthy(s.private, "private sample")
    local slot = s.private.slots[1]
    local icon = slot.sample
    T.truthy(icon:GetTexture() and icon:IsVisible())
    T.eq(icon:GetParent(), slot)
    T.falsy(slot:IsMouseEnabled() or slot:IsProtected())
    T.isnil(ns.Layout.Peek("party"))
    P.Set("sortBy", "index")
    T.eq(P.Sample(3), tile)
    T.truthy(rows(ns, P.Sample(2)).dispel.sample:IsVisible(), "Dawnguard keeps the dispel cue")
    P.Set("private.anchor", "tile")
    P.Set("private.side", "left")
    P.Set("private.size", 24)
    P.Set("private.sampleColor", { 0.5, 0.6, 0.7 })
    P.Set("private.alpha", 0.55)
    T.eq(select(3, slot:GetPoint()), "TOPLEFT")
    T.near(slot:GetWidth(), 20)
    T.rgb({ icon:GetVertexColor() }, { 0.5, 0.6, 0.7 })
    T.near(icon:GetEffectiveAlpha(), 0.55)
    P.Set("private.count", 0)
    T.falsy(icon:IsVisible())
    P.Set("private.count", nil)
    T.truthy(icon:IsVisible())
    DUI.SetTestMode(false)
    T.falsy(icon:IsVisible())
    T.eq(stub.privateAnchorSeq, seq, "no API call on a fixture")
    W.Clean()
end)

T.test("party S4: a preview masks live anchors without removing them before combat", function()
    local DUI, ns = W.Load()
    local P = ns.Party
    local live = W.Private(P.Header())
    T.eq(T.count(live), 4)
    DUI.SetTestMode(true)
    local sample = rows(ns, P.Sample(1)).private.slots[1].sample
    T.truthy(sample:IsVisible())
    for id, a in pairs(live) do
        T.eq(stub.privateAnchors[id], a)
        T.falsy(a.parent:IsVisible())
    end
    stub.EnterCombat()
    T.falsy(sample:IsVisible())
    for id, a in pairs(live) do
        T.eq(stub.privateAnchors[id], a)
        T.truthy(a.parent:IsVisible())
    end
    stub.LeaveCombat()
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)

T.test("party S4: a debuff move between fights in a match also moves its plain private parents", function()
    local _, ns = W.Load()
    local P, tile = ns.Party, ns.Party.Tile(1)
    local old = W.Private(tile.Frame().frame)
    T.eq(T.count(old), 2)
    stub.SetRestriction("PvPMatch", true)
    P.Set("private.anchor", "tile")
    P.Set("debuff.side", "left")
    P.Set("debuff.count", 1)
    geometry(ns, tile)
    for id, a in pairs(old) do
        T.eq(stub.privateAnchors[id], a)
        T.truthy(a.parent:IsVisible())
    end
    stub.SetRestriction("PvPMatch", false)
    geometry(ns, tile)
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)
