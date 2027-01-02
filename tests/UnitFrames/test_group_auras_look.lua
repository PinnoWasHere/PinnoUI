-- Study 041-C B Quiet Helpful on the Party and Raid aura icons (docs/tasks/p2-group-auras.yaml).
local stub = require("stub")
require("former_look").Quiet()
local W = require("party_world")

local function rows(ns, tile)
    return ns.PlayerAuras.For(tile.key, tile.unit, tile.description.auraRules).Set()
end

local function hex(ns, c) return ns.Style.ToHex(c) end

local function color(ns, region)
    local r, g, b, a = region:GetVertexColor()
    return hex(ns, { stub.Plain(r), stub.Plain(g), stub.Plain(b) }), stub.Plain(a)
end

local function ink(ns, fs)
    local r, g, b, a = fs:GetTextColor()
    return hex(ns, { stub.Plain(r), stub.Plain(g), stub.Plain(b) }), stub.Plain(a)
end

-- Every button the client made for a container's groups.
local function buttons(box)
    local out = {}
    for _, g in pairs(box.__groups) do
        for _, b in ipairs(g.buttons) do out[#out + 1] = b end
    end
    return out
end

T.test("group auras: party buffs take a graphite outline, debuffs keep the client's edge, both get backing, shadow and cream ink", function()
    local _, ns = W.Load()
    local GA, Icons = ns.Style.GROUP_AURA, ns.GroupHeader.AuraIcons
    local s = rows(ns, ns.Party.Tile(1))
    local buff, debuff = s.buff.container, s.debuff.container
    local made = Icons.Made(buff)
    T.truthy(made, "the buff row is tracked")
    for _, b in ipairs(buttons(buff)) do
        local q = made[b]
        T.truthy(q, "each buff button is painted")
        T.eq(#q.outline, 4)
        for _, t in ipairs(q.outline) do
            T.eq(color(ns, t), hex(ns, GA.edge.color))
            T.truthy(t:IsShown())
        end
        local px = ns.Geometry.Px(b, GA.edge.size)
        local _, _, _, _, oy = q.outline[1]:GetPoint(2)
        T.near(oy, -px, 1e-6, "outline thickness")
        T.eq(stub.Plain(q.parts.border:GetAlpha()), 0, "Daylight UI's buff shell steps aside")
        T.eq(color(ns, q.back), hex(ns, GA.back.color))
        local hx, a = color(ns, q.shadow)
        T.eq(hx, hex(ns, GA.shadow.color))
        T.near(a, GA.shadow.alpha, 1e-6)
        local _, _, _, sx, sy = q.shadow:GetPoint(1)
        T.near(sx, -ns.Geometry.Px(b, GA.shadow.spread), 1e-6)
        T.near(sy, -ns.Geometry.Px(b, GA.shadow.drop), 1e-6)
        T.eq(ink(ns, q.parts.duration), hex(ns, GA.ink.color))
        T.eq(ink(ns, q.parts.count), hex(ns, GA.ink.color))
    end
    local dmade = Icons.Made(debuff)
    local edges = 0
    for _, b in ipairs(buttons(debuff)) do
        local q = dmade[b]
        T.truthy(q, "each debuff button is painted")
        T.isnil(q.outline, "no outline over a debuff's dispel edge")
        T.truthy(q.shadow:IsShown() and q.back:IsShown())
        T.eq(ink(ns, q.parts.duration), hex(ns, GA.ink.color))
        if q.parts.edge then
            edges = edges + 1
            T.truthy(q.parts.edge:IsShown(), "the client's edge stays")
        end
    end
    T.truthy(edges > 0, "debuffs keep Daylight UI's edge")
    W.Clean()
end)

T.test("group auras: Daylight UI's other aura rows are left alone", function()
    local _, ns = W.Load()
    local Icons = ns.GroupHeader.AuraIcons
    rows(ns, ns.Party.Tile(1))
    local foreign = ns.Daylight.AuraRow(UIParent, "party1", { kind = "buffs" })
    local fdebuff = ns.Daylight.AuraRow(UIParent, "party1", { kind = "debuffs" })
    for _, row in ipairs({ foreign, fdebuff }) do
        T.isnil(Icons.Made(row.container), "not tracked")
        for _, b in ipairs(buttons(row.container)) do
            T.eq(ink(ns, b.__time), "#FFFFFF", "Daylight UI's white time")
            local own = 0
            for _, r in ipairs({ b:GetRegions() }) do
                if r:GetDrawLayer() == "BACKGROUND" and select(2, r:GetDrawLayer()) == -7 then own = own + 1 end
            end
            T.eq(own, 0, "no PenUltimate UI shadow")
        end
    end
    W.Clean()
end)

T.test("group auras: the Quiet look off gives Daylight UI's look back; on again restores it", function()
    local _, ns = W.Load()
    local P, Icons = ns.Party, ns.GroupHeader.AuraIcons
    local s = rows(ns, ns.Party.Tile(1))
    local made = Icons.Made(s.buff.container)
    local b = s.buff.container.__groups.buffs.button
    local q = made[b]
    T.truthy(P.Set("auraLook.on", false))
    T.falsy(q.shadow:IsShown() or q.back:IsShown())
    for _, t in ipairs(q.outline) do T.falsy(t:IsShown()) end
    T.eq(stub.Plain(q.parts.border:GetAlpha()), 1)
    T.eq(ink(ns, q.parts.duration), "#FFFFFF")
    T.truthy(P.Set("auraLook.on", nil))
    T.truthy(q.shadow:IsShown())
    T.eq(stub.Plain(q.parts.border:GetAlpha()), 0)
    T.eq(ink(ns, q.parts.duration), hex(ns, ns.Style.GROUP_AURA.ink.color))
    W.Clean()
end)

T.test("group auras: a change in a fight waits for its end, sizes go through Daylight UI's own text sizes", function()
    local _, ns = W.Load()
    local P, Icons, GA = ns.Party, ns.GroupHeader.AuraIcons, ns.Style.GROUP_AURA
    local s = rows(ns, ns.Party.Tile(1))
    local b = s.buff.container.__groups.buffs.button
    local q = Icons.Made(s.buff.container)[b]
    local db = s.debuff.container.__groups.rest.button
    local _, before = db.__time:GetFont()
    stub.EnterCombat()
    T.truthy(P.Set("auraEdge.color", { 0.5, 0.25, 0.75 }))
    T.truthy(P.Set("auraInk.debuffTime", 7))
    T.eq(color(ns, q.outline[1]), hex(ns, GA.edge.color), "locked buttons wait")
    stub.LeaveCombat()
    T.eq(color(ns, q.outline[1]), hex(ns, { 0.5, 0.25, 0.75 }))
    local _, after = db.__time:GetFont()
    T.truthy(after < before, "Daylight UI's time text took the smaller size")
    T.truthy(P.Set("auraLook.on", false))
    local _, native = db.__time:GetFont()
    T.near(native, before, 1e-6, "off: Daylight UI's own size")
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)

T.test("group auras: a recycled button keeps the look across roster changes", function()
    local _, ns = W.Load()
    local h, Icons = ns.Party.Header(), ns.GroupHeader.AuraIcons
    local s = rows(ns, ns.Party.Tile(1))
    local b = s.buff.container.__groups.buffs.button
    local q = Icons.Made(s.buff.container)[b]
    stub.EnterCombat()
    W.Assign(h:GetAttribute("child1"), "party2")
    stub.AuraAssign(b, true)
    stub.LeaveCombat()
    T.eq(Icons.Made(s.buff.container)[b], q)
    T.truthy(q.shadow:IsShown())
    T.eq(stub.Plain(q.parts.border:GetAlpha()), 0)
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)

T.test("group auras: test mode samples wear the same look", function()
    local DUI, ns = W.Load({ solo = true })
    local GA = ns.Style.GROUP_AURA
    DUI.SetTestMode(true)
    local s = rows(ns, ns.Party.Sample(1))
    local seen = 0
    for _, kind in ipairs({ "buff", "debuff" }) do
        for _, p in ipairs(s[kind].icons or {}) do
            seen = seen + 1
            T.truthy(p.groupLook.shadow:IsShown())
            T.eq(ink(ns, p.time), hex(ns, GA.ink.color))
            T.eq(p.groupLook.outline ~= nil, kind == "buff")
        end
    end
    T.truthy(seen > 0, "sample icons")
    W.Clean()
end)

T.test("group auras: Raid takes the same look and its own settings", function()
    local RW = require("raid_world")
    local _, ns = RW.Load({ raid = 10 })
    local R, Icons, GA = ns.Raid, ns.GroupHeader.AuraIcons, ns.Style.GROUP_AURA
    T.eq(R.Settings()["auraLook.on"], true)
    T.truthy(R.Set("buff.count", 2))
    local s = rows(ns, R.Tile(2))
    local made = Icons.Made(s.buff.container)
    T.truthy(made, "the raid buff row is tracked")
    local q = made[s.buff.container.__groups.buffs.button]
    T.eq(color(ns, q.outline[1]), hex(ns, GA.edge.color))
    T.truthy(R.Set("auraEdge.alpha", 0.5))
    local _, a = color(ns, q.outline[1])
    T.near(a, 0.5, 1e-6)
    T.eq(ns.Party.Settings()["auraEdge.alpha"], 1, "Party keeps its own")
    RW.Clean()
end)

-- == Scale, clearance, sample outline and backing size ==

local clip = require("chat_clip")

-- A buff button's outline width in physical px.
local function outlinePx(ns, b, q)
    local _, _, _, _, oy = q.outline[1]:GetPoint(2)
    return -oy / ns.Geometry.Px(b, 1)
end

T.test("group auras: Raid outline and shadow follow the row's final scale, and an ink change moves nothing", function()
    local RW = require("raid_world")
    local _, ns = RW.Load({ raid = 40 })
    local R, Icons, GA = ns.Raid, ns.GroupHeader.AuraIcons, ns.Style.GROUP_AURA
    R.Set("buff.count", 2)
    R.Set("debuff.count", 2)
    local s = rows(ns, R.Tile(1))
    local box = s.buff.container
    local b = box.__groups.buffs.button
    local q = Icons.Made(box)[b]
    local function check(why)
        local px = outlinePx(ns, b, q)
        T.near(px, ns.Geometry.Px(b, GA.edge.size) / ns.Geometry.Px(b, 1), 1e-6, why .. ": outline whole px at this scale")
        local _, _, _, _, sy = q.shadow:GetPoint(1)
        T.near(sy, -ns.Geometry.Px(b, GA.shadow.drop), 1e-6, why .. ": shadow drop at this scale")
        return px
    end
    local paired = check("paired")
    T.truthy(R.Set("auraInk.alpha", 0.9))
    T.near(check("ink changed"), paired, 1e-6, "an ink change keeps the outline")
    T.truthy(R.Set("debuff.count", 0))
    T.eq(rows(ns, R.Tile(1)).buff.container, box, "the same holder, unpaired")
    check("unpaired")
    T.truthy(R.Set("auraInk.alpha", 1))
    check("ink back")
    RW.Clean()
end)

T.test("group auras: the outline draws at its set size, even past a quarter of a small icon (D14)", function()
    local RW = require("raid_world")
    local _, ns = RW.Load({ raid = 40 })
    local R, Icons = ns.Raid, ns.GroupHeader.AuraIcons
    R.Set("buff.count", 2)
    R.Set("debuff.count", 2)
    T.truthy(R.Set("auraEdge.size", 4))
    for _, debuffs in ipairs({ 2, 0, 2 }) do
        T.truthy(R.Set("debuff.count", debuffs))
        local box = rows(ns, R.Tile(1)).buff.container
        local over = false
        for b, q in pairs(Icons.Made(box)) do
            local px = outlinePx(ns, b, q)
            local h = b:GetHeight() / ns.Geometry.Px(b, 1)
            T.near(px, ns.Geometry.Px(b, 4) / ns.Geometry.Px(b, 1), 1e-6, "the set 4 px outline")
            if 2 * px > h / 2 then over = true end
        end
        T.truthy(over, "a 4 px outline covers more than a quarter of the small icon")
    end
    RW.Clean()
end)

-- The forty-member grid as the client lays it out: each member at its header's offset, and each
-- row's buttons in a line from the container's corner, every group full.
local function layGrid(ns)
    local R = ns.Raid
    local l, holder = R.Layout(), R.Holder()
    for gi = 1, 8 do
        for j = 1, 5 do
            local b = R.Header(gi):GetAttribute("child" .. j)
            b:ClearAllPoints()
            b:SetPoint(l.corner, holder, l.corner, R.Offset(l, gi, j))
        end
    end
end

-- Button screen rects: the client lays a row's buttons in a line from the container's corner,
-- every group full. The harness refuses anchors on them, so they are solved here.
local function layRow(row)
    local box = row.container
    local l, _, t = clip.Screen(box)
    local es = box:GetEffectiveScale()
    local out, k = {}, 0
    for _, key in ipairs(box.__groupOrder) do
        local g = box.__groups[key]
        local w, h, gap = g.layout.elementWidth * es, g.layout.elementHeight * es, g.layout.elementSpacing * es
        for i = 1, g.max or 0 do
            local b = g.buttons and g.buttons[i]
            if b and l then
                local x = l + k * (w + gap)
                out[b] = { l = x, r = x + w, t = t, b = t - h }
                k = k + 1
            end
        end
    end
    return out
end

local function rect(region)
    local l, r, t, b = clip.Screen(region)
    return l and { l = l, r = r, t = t, b = b }
end

local FRAC = { TOPLEFT = { 0, 1 }, TOPRIGHT = { 1, 1 }, BOTTOMLEFT = { 0, 0 }, BOTTOMRIGHT = { 1, 0 } }

-- A layer anchored by two corners to its button, in screen units.
local function layerRect(layer, at)
    local es = layer:GetParent():GetEffectiveScale()
    local x, y = {}, {}
    for i = 1, 2 do
        local own, _, to, ox, oy = layer:GetPoint(i)
        local f, g = FRAC[own], FRAC[to]
        x[f[1]] = at.l + g[1] * (at.r - at.l) + ox * es
        y[f[2]] = at.b + g[2] * (at.t - at.b) + oy * es
    end
    return { l = x[0], r = x[1], t = y[1], b = y[0] }
end

local function meets(a, b)
    local e = 1e-6
    return a and b and a.l < b.r - e and b.l < a.r - e and a.b < b.t - e and b.b < a.t - e
end

-- Every shadow and backing of every member against every other member's tile and dispel square:
-- how many are hidden, and how many reach another member.
local function sweep(ns)
    local R, Icons = ns.Raid, ns.GroupHeader.AuraIcons
    layGrid(ns)
    local sets = {}
    for i = 1, 40 do sets[i] = rows(ns, R.Tile(i)) end
    local hidden, reach = 0, 0
    for i, s in ipairs(sets) do
        for _, kind in ipairs({ "buff", "debuff" }) do
            local row = s[kind]
            if row and row:IsShown() then
                local at = layRow(row)
                for b, q in pairs(Icons.Made(row.container) or {}) do
                    if at[b] then
                        for _, layer in ipairs({ q.shadow, q.back }) do
                            if not layer:IsShown() then
                                hidden = hidden + 1
                            else
                                local painted = layerRect(layer, at[b])
                                for j, other in ipairs(sets) do
                                    if j ~= i and (meets(painted, rect(other.frame))
                                            or meets(painted, other.dispel and rect(other.dispel.square))) then
                                        reach = reach + 1
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return hidden, reach
end

T.test("group auras: Raid shadow and backing draw as set, over the next member's tile and dispel cue (D14 U7)", function()
    local RW = require("raid_world")
    for _, case in ipairs({
        { name = "default", tight = true },
        { name = "growing left", growH = "left" },
        { name = "growing up", growV = "up" },
        { name = "rows", direction = "rows" },
        { name = "wide gaps", groupSpacing = 60, spacing = 30 },
    }) do
        local _, ns = RW.Load({ raid = 40 })
        local R = ns.Raid
        for _, key in ipairs({ "growH", "growV", "direction", "groupSpacing", "spacing" }) do
            if case[key] ~= nil then T.truthy(R.Set(key, case[key]), case.name .. " " .. key) end
        end
        R.Set("buff.count", 2)
        R.Set("debuff.count", 2)
        local hidden, reach = sweep(ns)
        T.eq(hidden, 0, case.name .. ": no shadow or backing is dropped")
        if case.tight then T.truthy(reach > 0, case.name .. ": a shadow or backing overlaps a neighbor") end
        RW.Clean()
    end
end)

T.test("group auras: test mode buff samples swap their own outline for the Quiet one", function()
    local DUI, ns = W.Load({ solo = true })
    local P = ns.Party
    DUI.SetTestMode(true)
    local function samples() return rows(ns, ns.Party.Sample(1)).buff.icons end
    local function any(list)
        for _, t in ipairs(list or {}) do
            if t:IsShown() then return true end
        end
        return false
    end
    for _, p in ipairs(samples()) do
        T.falsy(any(p.outline), "the sample's own outline is hidden under the Quiet look")
        T.truthy(any(p.groupLook.outline), "the Quiet outline shows")
    end
    for _, case in ipairs({ { "auraEdge.size", 0 }, { "auraEdge.alpha", 0 } }) do
        T.truthy(P.Set(case[1], case[2]))
        for _, p in ipairs(samples()) do
            T.falsy(any(p.outline) or any(p.groupLook.outline), case[1] .. " 0: no outline at all")
        end
        T.truthy(P.Set(case[1], nil))
    end
    T.truthy(P.Set("auraLook.on", false))
    for _, p in ipairs(samples()) do
        T.truthy(any(p.outline), "off: the sample's own outline is back")
        T.falsy(any(p.groupLook.outline))
    end
    T.truthy(P.Set("auraLook.on", nil))
    for _, p in ipairs(samples()) do T.falsy(any(p.outline), "on again: hidden again") end
    W.Clean()
end)

T.test("group auras: a redrawn sample row keeps its icons and Render.AuraQuiet's parts apart", function()
    local DUI, ns = W.Load({ solo = true })
    DUI.SetTestMode(true)
    T.truthy(ns.Party.Set("auraEdge.alpha", 0.5), "a redraw of the samples")
    local tile = ns.Party.Sample(1)
    T.truthy(tile, "the party samples survive a second dressing")
    for _, p in ipairs(rows(ns, tile).buff.icons) do
        T.isnil(p.quiet, "the group look does not take AuraBorder's parts.quiet")
        T.truthy(p.groupLook.outline[1]:IsShown())
    end
    DUI.SetTestMode(false)
    W.Clean()
    local RW = require("raid_world")
    local RDUI, rns = RW.Load({ raid = 10 })
    RDUI.SetTestMode(true)
    stub.RunTimers()
    stub.RunTickers()
    T.truthy(rns.Raid.Sample(20), "Raid shows its twenty samples")
    RDUI.SetTestMode(false)
    RW.Clean()
end)

T.test("group auras: the backing has its own size on Party and Raid", function()
    local _, ns = W.Load()
    local P, Icons = ns.Party, ns.GroupHeader.AuraIcons
    T.eq(P.Settings()["auraBack.size"], ns.Style.GROUP_AURA.back.size)
    local s = rows(ns, ns.Party.Tile(1))
    local b = s.buff.container.__groups.buffs.button
    local q = Icons.Made(s.buff.container)[b]
    local _, _, _, x0 = q.back:GetPoint(1)
    T.near(x0, 0, 1e-6, "the icon's own footprint by default")
    T.truthy(P.Set("auraBack.size", 2))
    local _, _, _, x, y = q.back:GetPoint(1)
    T.near(x, -ns.Geometry.Px(b, 2), 1e-6)
    T.near(y, ns.Geometry.Px(b, 2), 1e-6)
    local _, _, _, sx = q.shadow:GetPoint(1)
    T.near(sx, -ns.Geometry.Px(b, ns.Style.GROUP_AURA.shadow.spread), 1e-6, "the shadow keeps its own size")
    W.Clean()
    local RW = require("raid_world")
    local _, rns = RW.Load({ raid = 10 })
    T.eq(rns.Raid.Settings()["auraBack.size"], 0)
    T.truthy(rns.Raid.Set("auraBack.size", 3))
    T.eq(rns.Party.Settings()["auraBack.size"], 0, "Party keeps its own")
    RW.Clean()
    for _, page in ipairs({ "Settings/WorkspaceGroup.lua", "Settings/WorkspaceRaid.lua" }) do
        local fh = assert(io.open(stub.PLUGIN_DIR .. page, "rb"))
        local text = fh:read("*a")
        fh:close()
        T.truthy(text:find('layer("auraBack", "Backing", "size",', 1, true), page .. " shows Backing size")
    end
end)

-- == The ink's own font and outline (D15; docs/tasks/group-aura-font.yaml) ==

local function fontOf(fs) local f, _, fl = fs:GetFont(); return f, fl end

T.test("group auras font: the default follows General and draws what Daylight UI drew", function()
    local _, ns = W.Load()
    local P, Icons = ns.Party, ns.GroupHeader.AuraIcons
    T.eq(P.Settings()["auraInk.font"], "pinlineGeneral")
    T.eq(P.Settings()["auraInk.outline"], "general")
    local s = rows(ns, ns.Party.Tile(1))
    local b = s.buff.container.__groups.buffs.button
    local q = Icons.Made(s.buff.container)[b]
    local f0, fl0 = fontOf(q.parts.duration)
    T.truthy(P.Set("auraEdge.alpha", 0.5))
    local f1, fl1 = fontOf(q.parts.duration)
    T.eq(f1, f0, "no pick, no change")
    T.eq(fl1, fl0)
    W.Clean()
end)

T.test("group auras font: a pick reaches every time and stack text, then follows back on reset", function()
    local _, ns = W.Load()
    local P, Icons = ns.Party, ns.GroupHeader.AuraIcons
    local key = "AsapCondensed700"
    local file = ns.Media.FontFile(key)
    T.truthy(file and file ~= ns.Media.FontFile(ns.Media.GENERAL), "a font other than General's")
    local s = rows(ns, ns.Party.Tile(1))
    local all = {}
    for _, kind in ipairs({ "buff", "debuff" }) do
        local made = Icons.Made(s[kind].container)
        for _, btn in ipairs(buttons(s[kind].container)) do all[#all + 1] = made[btn] end
    end
    T.truthy(#all > 0)
    local was = {}
    for i, q in ipairs(all) do was[i] = { fontOf(q.parts.duration) } end
    T.truthy(P.Set("auraInk.font", key))
    T.truthy(P.Set("auraInk.outline", "THICKOUTLINE"))
    for _, q in ipairs(all) do
        for _, fs in ipairs({ q.parts.duration, q.parts.count }) do
            local f, fl = fontOf(fs)
            T.eq(f, file)
            T.eq(fl, "THICKOUTLINE")
        end
    end
    T.truthy(P.Set("auraInk.font", nil))
    T.truthy(P.Set("auraInk.outline", nil))
    for i, q in ipairs(all) do T.eq(fontOf(q.parts.duration), was[i][1], "follows General again") end
    T.truthy(P.Set("auraInk.font", key))
    T.truthy(P.Set("auraLook.on", false))
    for i, q in ipairs(all) do T.eq(fontOf(q.parts.duration), was[i][1], "look off: Daylight UI's font") end
    T.truthy(P.Set("auraLook.on", nil))
    for _, q in ipairs(all) do T.eq(fontOf(q.parts.count), file, "look on again") end
    W.Clean()
end)

T.test("group auras font: a size change keeps the pick, a pick survives a reload", function()
    local _, ns = W.Load()
    local P, Icons = ns.Party, ns.GroupHeader.AuraIcons
    local key = "AsapCondensed700"
    local file = ns.Media.FontFile(key)
    local s = rows(ns, ns.Party.Tile(1))
    local db = s.debuff.container.__groups.rest.button
    local q = Icons.Made(s.debuff.container)[db]
    T.truthy(P.Set("auraInk.font", key))
    T.truthy(P.Set("auraInk.debuffTime", 7))
    local f, size = q.parts.duration:GetFont()
    T.eq(f, file, "the resized text keeps the pick")
    T.near(size, 7, 1e-6)
    local saved = _G.DaylightUIDB
    W.Clean()
    local _, ns2 = W.Load({ saved = saved })
    T.eq(ns2.Party.Settings()["auraInk.font"], key, "saved")
    local s2 = rows(ns2, ns2.Party.Tile(1))
    for _, kind in ipairs({ "buff", "debuff" }) do
        local made = ns2.GroupHeader.AuraIcons.Made(s2[kind].container)
        for _, btn in ipairs(buttons(s2[kind].container)) do
            T.eq(fontOf(made[btn].parts.duration), ns2.Media.FontFile(key), "after reload: " .. kind)
        end
    end
    W.Clean()
end)

T.test("group auras font: test mode samples take the pick, Raid has its own key", function()
    local DUI, ns = W.Load({ solo = true })
    local key = "AsapCondensed700"
    DUI.SetTestMode(true)
    T.truthy(ns.Party.Set("auraInk.font", key))
    for _, kind in ipairs({ "buff", "debuff" }) do
        for _, p in ipairs(rows(ns, ns.Party.Sample(1))[kind].icons) do
            T.eq(fontOf(p.time), ns.Media.FontFile(key), "sample time " .. kind)
            T.eq(fontOf(p.count), ns.Media.FontFile(key), "sample count " .. kind)
        end
    end
    DUI.SetTestMode(false)
    W.Clean()
    local RW = require("raid_world")
    local _, rns = RW.Load({ raid = 10 })
    T.eq(rns.Raid.Settings()["auraInk.font"], "pinlineGeneral")
    T.truthy(rns.Raid.Set("auraInk.font", key))
    T.eq(rns.Party.Settings()["auraInk.font"], "pinlineGeneral", "Party keeps its own")
    RW.Clean()
    for _, page in ipairs({ "Settings/WorkspaceGroup.lua", "Settings/WorkspaceRaid.lua" }) do
        local fh = assert(io.open(stub.PLUGIN_DIR .. page, "rb"))
        local text = fh:read("*a")
        fh:close()
        T.truthy(text:find('field("auraInk.font"', 1, true), page .. " shows the font picker")
        T.truthy(text:find("private aura text", 1, true), page .. " says private text is the game's")
    end
end)
