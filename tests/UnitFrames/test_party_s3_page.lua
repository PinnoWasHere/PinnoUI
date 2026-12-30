local stub = require("stub")
local W = require("party_world")

local function set(ns, tile)
    return ns.PlayerAuras.For(tile.key, tile.unit, tile.description.auraRules).Set()
end

T.test("party S3: the Party page exposes both rows and every drawn cue layer, with working local resets", function()
    local _, ns = W.Load({ on = false })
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
    local function edit(k, value, expected)
        local o = controls[k]
        T.truthy(o and o.reset, "missing control " .. k)
        T.truthy(o.reset.isDefault())
        o.set(value)
        T.falsy(o.reset.isDefault())
        local v = ns.Party.Settings()[k]
        if type(value) == "table" then
            T.eq(ns.Style.ToHex(v), ns.Style.ToHex(value))
        else
            T.eq(v, expected or value)
        end
        o.reset.run()
        T.truthy(o.reset.isDefault())
        T.isnil(rawget(ns.Layout.Peek("party"), k))
    end
    local color = { 0.3, 0.45, 0.79 }
    for _, k in ipairs({ "buff.", "debuff." }) do
        edit(k .. "count", 1)
        edit(k .. "grow", "left")
        edit(k .. "side", "left")
        edit(k .. "gap", 17)
        edit(k .. "size", 20)
        edit(k .. "alpha", 64, 0.64)
        edit(k .. "color", color)
        edit(k .. "wellAlpha", 34, 0.34)
    end
    for _, k in ipairs({ "Magic", "Disease", "Poison", "Curse", "Bleed", "Enrage", "None" }) do
        edit("dispel." .. k, color)
    end
    edit("dispel.size", 8)
    edit("dispel.alpha", 56, 0.56)
    edit("dispelTint.on", true)
    for _, k in ipairs({ "dispelTint.", "dispelRim." }) do
        edit(k .. "color", color)
        edit(k .. "alpha", 63, 0.63)
        edit(k .. "size", 2)
    end
    T.falsy(ns.Party.Set("buff.count", stub.Secret(3)))
    T.falsy(ns.Party.Set("dispel.Magic", { 1, stub.Secret(1), 1 }))
    T.falsy(ns.Party.Set("debuff.side", "top"))
    T.isnil(ns.Party.Header())
    T.isnil(ns.Layout.Peek("player"))
    T.isnil(ns.Layout.Peek("target"))
    ns.Workspace.Close()
    W.Clean()
end)

T.test("party S3: plain samples use static icons and only Dawnguard has a dispel, even when the order changes", function()
    local DUI, ns = W.Load({ solo = true })
    local P = ns.Party
    DUI.SetTestMode(true)
    local function check(n)
        local lit, buffs, debuffs = 0, 0, 0
        for i = 1, n do
            local tile = P.Sample(i)
            local s, f = set(ns, tile), tile.Frame()
            T.truthy(s.buff and s.debuff and s.dispel, "sample aura set")
            T.isnil(s.dispel.container, "no live client group on a sample")
            for _, row in ipairs({ s.buff, s.debuff }) do
                T.isnil(row.container)
                for _, icon in ipairs(row.icons) do
                    if icon.frame:IsVisible() then
                        T.truthy(icon.icon:GetTexture())
                        if row == s.buff then buffs = buffs + 1 else debuffs = debuffs + 1 end
                    end
                end
            end
            if s.dispel.sample and s.dispel.sample:IsVisible() then
                lit = lit + 1
                T.eq(stub.Text(f.rail.name), W.Named("Dawnguard Hale"))
                T.truthy(s.debuff.icons[1].frame:IsVisible())
                T.near(stub.Plain(s.dispel.sample:GetVertexColor()), 114 / 255)
            end
        end
        T.eq(lit, 1)
        T.truthy(buffs >= 4 and debuffs >= 2)
    end
    check(4)
    T.isnil(ns.Layout.Peek("party"))
    local dawn = set(ns, P.Sample(2))
    P.Set("showPlayer", true)
    P.Set("sortBy", "index")
    check(5)
    T.eq(set(ns, P.Sample(3)), dawn)
    P.Set("dispel.Magic", { 0.15, 0.26, 0.57 })
    T.near(stub.Plain(dawn.dispel.sample:GetVertexColor()), 0.15)
    P.Set("buff.count", 1)
    T.falsy(dawn.buff.icons[2] and dawn.buff.icons[2].frame:IsVisible())
    P.Set("debuff.count", 0)
    T.truthy(dawn.dispel.sample:IsVisible())
    T.falsy(dawn.debuff and dawn.debuff:IsVisible())
    stub.EnterCombat()
    T.falsy(dawn.dispel.sample:IsVisible())
    T.falsy(dawn.buff:IsVisible())
    stub.LeaveCombat()
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)

T.test("party S3: actual row anchors clear the whole member and each other, including inward growth", function()
    local _, ns = W.Load()
    local P, tile = ns.Party, ns.Party.Tile(1)
    P.Set("auras.join", "stack")
    local s, frame = set(ns, tile), tile.Frame().frame
    local function check()
        local st = P.Settings()
        local low
        for _, kind in ipairs({ "buff", "debuff" }) do
            local row = s[kind]
            T.truthy(row, "no " .. kind .. " holder")
            local right = st[kind .. ".side"] == "right"
            local leftward = st[kind .. ".grow"] == "left"
            local n = st[kind .. ".count"] * (kind == "debuff" and 3 or 1)
            local scale = row:GetScale()
            local pt, base, rel, dx, dy = row:GetPoint()
            T.eq(base, frame)
            T.eq(pt, leftward and "TOPRIGHT" or "TOPLEFT")
            T.eq(rel, right and "TOPRIGHT" or "TOPLEFT")
            T.eq(row.container.__anchorPoint, pt)
            local g = row.container.__groups[kind == "debuff" and "mine" or "buffs"]
            local l = g.layout
            T.near(l.elementWidth * ns.Player.REF, st[kind .. ".size"])
            local span = n * l.elementWidth + (n - 1) * l.elementSpacing
            local nearest = (right and dx or -dx) - (right == leftward and span or 0)
            local reach, side = ns.Portrait.Reach("party")
            T.near(nearest * scale * ns.Player.REF, st[kind .. ".gap"] + (side == st[kind .. ".side"] and reach or 0),
                1e-6, "past the badge on its side")
            local top = st.railHeight - dy * scale * ns.Player.REF
            local bottom = top + l.elementHeight * scale * ns.Player.REF
            local rise = (kind == "buff" and 9 or 12) * 0.6 * scale * ns.Player.REF
            T.eq(scale, 1, "a tile row is drawn at its set size and may overhang the member")
            if low and st["buff.side"] == st["debuff.side"] then T.truthy(low <= top - rise + 0.001) end
            low = bottom
        end
    end
    check()
    P.Set("width", 120)
    P.Set("height", 16)
    P.Set("railHeight", 10)
    P.Set("stripGap", 0)
    P.Set("stripHeight", 2)
    P.Set("spacing", 0)
    P.Set("buff.size", 24)
    P.Set("debuff.size", 24)
    P.Set("debuff.grow", "left")
    check()
    P.Set("debuff.side", "left")
    check()
    P.Set("buff.side", "left")
    check()
    W.Clean()
end)
