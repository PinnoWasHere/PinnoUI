local stub = require("stub")
local W = require("party_world")

local function visit(ns)
    ns.Workspace.Open("party")
    local window, controls = ns.Workspace.Window(), {}
    for _, tab in ipairs(T.sections(window)) do
        tab:GetScript("OnClick")(tab)
        for _, row in ipairs(window.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if c and c.o.key then controls[c.o.key] = c.o end
            end
        end
    end
    return controls
end

T.test("party S6: all new controls are local, validated and resettable, including every Ivory layer", function()
    local _, ns = W.Load({ on = false })
    local P, controls = ns.Party, visit(ns)
    T.isnil(ns.Layout.Peek("party"))
    local function fields(prefix, keys)
        for name in keys:gmatch("%S+") do
            local key = prefix .. name
            local c = controls[key]
            T.truthy(c and c.reset and c.reset.isDefault(), key)
            T.falsy(P.Set(key, stub.Secret(c.get())))
            T.truthy(c.reset.isDefault())
            local spec = P.SETTINGS[key]
            if spec == "color" then c.set({ 0.15, 0.22, 0.37 })
            elseif spec == "switch" then c.set(not c.get())
            elseif spec.lo then c.set(c.get() == c.min and c.max or c.min)
            else c.set(c.get() == spec[1] and spec[2] or spec[1]) end
            T.falsy(c.reset.isDefault(), "edit " .. key)
            c.reset.run()
            T.isnil(rawget(ns.Layout.Peek("party"), key))
        end
    end
    fields("", "lean fillFrom")
    for _, k in ipairs({ "buff", "debuff", "private" }) do fields(k .. ".", "anchor x y") end
    fields("cast.", "on height gap reverse")
    fields("castCompleted.", "hold")
    fields("castFace.", "stop alpha")
    fields("castShape.", "cut tail")
    fields("castWell.", "color alpha")
    for _, state in ipairs(ns.PlayerTiming.STATES) do
        fields(ns.PlayerTiming.STATE_GROUP[state] .. ".", "color1 color2 color3")
    end
    fields("castProtected.", "rim")
    fields("castInterrupted.", "rim")
    for _, k in ipairs({ "castRim", "castGlow", "castEdge" }) do fields(k .. ".", "source custom alpha size") end
    fields("castBloom.", "source custom alpha softness spread")
    fields("castShadow.", "color alpha softness spread x y")
    for _, k in ipairs({ "castHatch", "castFault", "castTicks" }) do fields(k .. ".", "color alpha size") end
    for _, k in ipairs({ "castSpell", "castTime" }) do fields(k .. ".", "show custom alpha size") end
    T.isnil(P.Header())
    T.isnil(ns.Layout.Peek("player"))
    T.isnil(ns.Layout.Peek("target"))
    ns.Workspace.Close()
    W.Clean()
end)

T.test("party S6: member spacing is drawn as set and a cast strip may overlap the next member, even at changing scales (D14)", function()
    local DUI, ns = W.Load()
    local P = ns.Party
    local h, tile = P.Header(), P.Tile(1)
    local holder, f = h:GetParent(), tile.Frame()
    T.truthy(P.Settings()["cast.on"])
    local c = tile.cast
    local function check(t, height, gap)
        local frame, cast = t.Frame(), t.cast
        local g, a, s = frame.px, cast.state.at, P.Settings()
        local function px(n) return ns.Layout.Px(n, g.k / ns.Player.REF) end
        T.eq(a.host, frame.frame)
        T.eq(a.W, px(s.width - ns.Style.PARTY.strip.lane), "clear of the slanted ends")
        T.eq(a.top, px(s.height + s.stripGap + s.stripHeight + gap), "the set gap under the power strip")
        T.eq(cast.bar.W, a.W)
        T.eq(cast.bar.H, px(height))
        T.eq(a.band, 0)
        local dy = -h:GetAttribute("yOffset") / ns.Geometry.Px(h, 1)
        T.near(dy, ns.Layout.Px(P.Settings().spacing, g.k / ns.Player.REF), 1e-5, "the set member spacing")
    end
    local PC = ns.Style.PARTY.cast
    check(tile, PC.h, PC.gap)
    T.near(-h:GetAttribute("yOffset") / ns.Geometry.Px(h, 1), ns.Style.PARTY.spacing)
    T.truthy(c.bar.label:IsShown() and c.bar.time:IsShown(), "cast text the player shows shows on a short strip")
    P.Set("spacing", 0)
    stub.EnterCombat()
    P.Set("cast.gap", 5)
    P.Set("cast.height", 24)
    P.Set("cast.height", 14)
    P.Set("width", 310)
    T.eq(c.bar.W, ns.Style.PARTY.body.w - ns.Style.PARTY.strip.lane, "the old width until the fight ends")
    T.eq(c.bar.H, PC.h, "and height")
    stub.LeaveCombat()
    check(tile, 14, 5)
    T.truthy(c.bar.label:IsShown() and c.bar.time:IsShown())
    DUI.SetTestMode(true)
    check(P.Sample(1), 14, 5)
    for _, scale in ipairs({ 0.77, 1.3, 1 }) do
        holder:SetScale(scale)
        stub.FireEvent("UI_SCALE_CHANGED")
        check(P.Sample(1), 14, 5)
        check(tile, 14, 5)
    end
    P.Set("cast.on", false)
    T.near(h:GetAttribute("yOffset"), 0)
    T.near(holder:GetHeight(), 4 * tile.opts.button:GetHeight())
    T.falsy(c.state.listening or c.holder:IsVisible())
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)

T.test("party S6: the mover ends at the last member's cast strip", function()
    local _, ns = W.Load()
    local P = ns.Party
    local h, tile = P.Header(), P.Tile(1)
    local _, tall = ns.Geometry.SizePx(h:GetAttribute("child1"))
    local px, body = ns.Geometry.Px(h, 1), tile.Frame().frame
    local dy = -h:GetAttribute("yOffset") / px
    local head = -select(5, body:GetPoint(1)) / ns.Geometry.Px(body, 1)
    T.near(h:GetParent():GetHeight() / px, 3 * (tall + dy) + head + tile.cast.Reach(), 1e-5)
    W.Clean()
end)

T.test("party S6: color, opacity and size edits repaint active casts and samples without switching the native bars", function()
    local DUI, ns = W.Load()
    local P, u = ns.Party, stub.units.party1
    local native = ns.Daylight.Setting("UnitFrames", "partyCastbar.enabled")
    u.cast = { name = "Long Spell", duration = stub.Duration(2.3), spellID = 116 }
    stub.FireEvent("UNIT_SPELLCAST_START", "party1", "C", 116)
    T.truthy(P.Set("cast.height", 15))
    local c = P.Tile(1).cast
    local ink = ns.Style.Hex("227755")
    for _, layer in ipairs({ "castRim", "castGlow", "castEdge", "castBloom" }) do
        T.truthy(P.Set(layer .. ".source", "custom"))
        T.truthy(P.Set(layer .. ".custom", ink))
        T.truthy(P.Set(layer .. ".alpha", 0.42))
    end
    P.Set("castNormal.color1", ink)
    P.Set("castRim.size", 2)
    P.Set("castFace.alpha", 0.55)
    P.Set("castSpell.custom", ink)
    P.Set("castTime.size", 9)
    local function check(part)
        local m = part.bar.mat.last
        T.rgb(m.stops[1], ink)
        T.near(m.alpha, 0.55)
        T.near(m.border.size, 2)
        T.near(m.border.alpha, 0.42)
        T.rgb(m.border.color, ink)
        T.rgb(m.bloom.color, ink)
        T.near(m.bloom.alpha, 0.42)
        T.rgb(m.accents.lead.color, ink)
        T.near(m.accents.lead.glowAlpha, 0.42)
        T.rgb(m.comic.slant.color, ink)
        T.near(m.comic.slant.alpha, 0.42)
        T.rgb({ part.bar.label:GetTextColor() }, ink)
        T.near(select(2, part.bar.time:GetFont()) * ns.Player.REF, 9)
    end
    check(c)
    DUI.SetTestMode(true)
    check(P.Sample(1).cast)
    P.Set("castWell.color", ink)
    T.rgb(P.Sample(1).cast.bar.mat.last.well, ink)
    T.eq(ns.Daylight.Setting("UnitFrames", "partyCastbar.enabled"), native)
    W.Clean()
end)

T.test("party S6: cast geometry and text track the Party page on both an active strip and Ironfell", function()
    local DUI, ns = W.Load()
    local P = ns.Party
    local live = P.Tile(1).cast
    stub.units.party1.cast = { name = stub.Secret("An unmeasurable spell name"), duration = stub.Duration(1) }
    stub.FireEvent("UNIT_SPELLCAST_START", "party1", "A")
    DUI.SetTestMode(true)
    local test = P.Sample(1).cast
    P.Set("lean", "bottom")
    P.Set("cast.reverse", true)
    P.Set("cast.height", 9)
    P.Set("width", 120)
    P.Set("castShape.cut", 3)
    P.Set("castShape.tail", 1)
    for _, part in ipairs({ live, test }) do
        local b = part.bar
        local r = b.mat.last
        T.eq(r.side, "right")
        T.eq(r.lean, "bottom")
        T.eq(r.tail.lean, "top")
        T.eq(r.cut, 3)
        T.eq(r.tail.cut, 1)
        T.eq(r.fillFrom, "right")
        T.truthy(b.label:IsShown() and b.time:IsShown())
        T.truthy(b.label:GetWidth() * ns.Player.REF < 120 - 2 * ns.Style.TIMING.inset)
        T.near(select(2, b.label:GetFont()) * ns.Player.REF, P.Settings()["castSpell.size"], 1e-6, "the set text size")
    end
    T.truthy(issecretvalue(live.bar.label:GetText()))
    T.eq(stub.Text(test.bar.label), "Slam")
    P.Set("cast.height", 8)
    T.truthy(live.bar.label:IsShown() and test.bar.time:IsShown(), "a short strip keeps the text the player shows")
    P.Set("cast.height", 15)
    P.Set("castSpell.show", false)
    T.falsy(live.bar.label:IsShown() or test.bar.label:IsShown())
    T.truthy(test.bar.time:IsShown() and live.bar.time:IsShown())
    W.Clean()
end)
