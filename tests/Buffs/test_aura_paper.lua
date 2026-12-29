local W = require("player_world")

-- The Paper tags look of the aura rows (Study 071 B; PinnoUI/Buffs/AuraPaper.lua) on the Player's and the group's icons.

local function rows(ns) return ns.PlayerAuras.Set() end

local function near(t, c, msg)
    local r, g, b = t:GetVertexColor()
    for i, v in ipairs({ r, g, b }) do T.near(v, c[i], 1e-3, msg) end
end

T.test("paper tags: the shipped look; a buff has ink and a paper tag that starts at the art's foot", function()
    local _, ns = W.load()
    local S = ns.Style.AURA.paper
    T.eq(ns.Player.DEFAULTS["auras.look"], "paper")
    local c = rows(ns).buff
    local btn = c.__groups.all.button
    local m = c.buttons[btn].paper
    T.truthy(m and m.on)
    near(m.ink, S.ink)
    near(m.fill, S.color)
    local px = ns.Geometry.Px(btn, 1)
    local _, _, _, x, y = m.tag:GetPoint(1)
    local _, _, _, artX = c.buttons[btn].icon:GetPoint(1)
    local art = c.dims[1] - 2 * artX
    T.near(x, artX - px, 1e-6)
    T.near(y, artX, 0.1 * px, "over the frame's foot")
    T.near(m.tag:GetWidth(), art + 2 * px, 0.1 * px)
    T.near(m.tag:GetHeight(), art * S.tag, px)
    near({ GetVertexColor = function() return c.buttons[btn].time:GetTextColor() end }, S.text, "ink text on paper")
end)

T.test("paper tags: a live time stands on paper of its own, inside the tag, for when the client shows no tag", function()
    local _, ns = W.load()
    for _, kind in ipairs({ "buff", "debuff" }) do
        local c = rows(ns)[kind]
        local btn = c.__groups.all.button
        local parts = c.buttons[btn]
        local m = parts.paper
        T.truthy(m.back:IsShown(), kind)
        near(m.back, ns.Style.AURA.paper.color, "the ink text's own ground")
        T.eq(m.back:GetParent(), btn, "not on the cooldown, which may hide")
        T.near(m.back:GetHeight(), m.tag:GetHeight(), 1e-6, kind)
        local _, at = m.back:GetPoint(1)
        T.eq(at, parts.time, "as wide as the time")
    end
    local snapped = {}
    ns.Render.Unsnapped = (function(was) return function(t) snapped[t] = false return was(t) end end)(ns.Render.Unsnapped)
    local m = {}
    ns.AuraPaper.Dress(CreateFrame("Button"), m, { icon = UIParent:CreateTexture(), time = UIParent:CreateFontString(), w = 30, h = 22 },
        rows(ns).buff.look.paper)
    T.eq(snapped[m.paper.back], false, "an empty time's paper, 0 wide, is not rounded up to a px")
    ns.Player.Set("auras.buffTimers", false)
    local c = rows(ns).buff
    T.falsy(c.buttons[c.__groups.all.button].paper.back:IsShown(), "no time, no paper")
end)

T.test("paper tags: the tag, the ink and the plate follow the icon's size", function()
    local _, ns = W.load()
    local c = rows(ns).debuff
    local btn = c.__groups.all.button
    ns.Player.Set("auras.debuffSize", 24)
    local m = c.buttons[btn].paper
    local was, plate = m.tag:GetHeight(), m.plate:GetHeight()
    ns.Player.Set("auras.debuffSize", ns.Player.Store()["auras.debuffSize"] * 2)
    T.near(m.tag:GetHeight(), was * 2, was * 0.1)
    T.near(m.plate:GetHeight(), plate * 2, plate * 0.1)
end)

T.test("paper tags: rows leave room for the tag, and none when no time shows", function()
    local _, ns = W.load()
    local PA, st = ns.PlayerAuras, ns.Player.Store()
    local on = PA.Plan(st, 300, 40, 0).buff
    local S = ns.Style.AURA.paper
    T.near(on.drop, on.w * S.tag * (1 - 2 * S.line), 1e-6)
    local d = PA.Plan(st, 300, 40, 0).debuff
    T.truthy(d.drop > 0 and d.drop < d.w * S.tag * (1 - 2 * (S.line + S.rim)), "the tag covers a debuff's rim")
    ns.Player.Set("auras.buffTimers", false)
    T.eq(PA.Plan(ns.Player.Store(), 300, 40, 0).buff.drop, 0)
end)

T.test("paper tags: a buff you can purge is as plain as the others until its switch is on", function()
    local _, ns = W.load()
    local c = rows(ns).buff
    local btn = c.__groups.all.button
    local asked = {}
    btn.AddDispelTypeTexture = function(_, tex) asked[tex] = true end
    local m = c.buttons[btn].paper
    ns.Player.Set("auras.paperTag", 0.6)
    T.falsy(next(asked), "nothing for the client to color")
    T.falsy(m.typed:IsShown())
    ns.Player.Set("auras.paperPurge", true)
    T.truthy(asked[m.typed] and asked[m.rim])
end)

T.test("paper tags: another look takes every piece off, and paper puts them on again", function()
    local _, ns = W.load()
    local c = rows(ns).buff
    local btn = c.__groups.all.button
    local p = c.buttons[btn]
    for _, look in ipairs({ "quiet", "daylight" }) do
        ns.Player.Set("auras.look", look)
        T.falsy(p.paper.on, look)
        for _, k in ipairs({ "ink", "back", "tag", "plate" }) do T.falsy(p.paper[k]:IsShown(), look .. " " .. k) end
        ns.Player.Set("auras.look", "paper")
        T.truthy(p.paper.on)
        T.truthy(p.paper.tag:IsShown())
    end
end)

T.test("paper tags: party and raid icons wear it, sized from the icon", function()
    local _, ns = require("party_world").Load()
    local tile = ns.Party.Tile(1)
    local set = ns.PlayerAuras.For(tile.key, tile.unit, tile.description.auraRules).Set()
    for _, kind in ipairs({ "buff", "debuff" }) do
        local made, n = ns.GroupHeader.AuraIcons.Made(set[kind].container), 0
        for _, q in pairs(made) do
            n = n + 1
            T.truthy(q.paper and q.paper.on, kind)
            T.near(q.paper.plate:GetHeight(), set.plan[kind].w * ns.Style.AURA.paper.count, 0.51 * ns.Geometry.Px(q.paper.plate, 1), kind)
        end
        T.truthy(n > 0, kind)
    end
end)

-- Forty members hold eight hundred icons, so a part no icon shows is a cost at each login.
T.test("paper tags: a raid icon inside its tile has no tag's parts until its row wears one", function()
    local RW = require("raid_world")
    local _, ns = RW.Load({ raid = 5 })
    local R = ns.Raid
    local function icons()
        local set, out = ns.PlayerAuras.For(R.Tile(1).key, "raid1", "party").Set(), {}
        for _, q in pairs(ns.GroupHeader.AuraIcons.Made(set.debuff.container)) do out[#out + 1] = q.paper end
        return out
    end
    T.truthy(#icons() > 0, "the debuffs' icons")
    for _, m in ipairs(icons()) do T.truthy(m.on and m.tag == nil and m.back == nil) end
    R.Set("debuff.timer", true)
    R.Set("debuff.anchor", "tile")
    require("stub").RunTimers()
    local tagged = icons()
    T.truthy(#tagged > 0)
    for _, m in ipairs(tagged) do T.truthy(m.tag and m.tag:IsShown()) end
    R.Set("debuff.anchor", "corner")
    require("stub").RunTimers()
    for _, m in ipairs(icons()) do T.falsy(m.tag and m.tag:IsShown()) end
    RW.Clean()
end)
