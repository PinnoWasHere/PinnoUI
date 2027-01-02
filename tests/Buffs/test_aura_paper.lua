local W = require("player_world")

-- The Paper tags look of the aura rows (Study 071 B; PenUltimateUI/Buffs/AuraPaper.lua) on the Player's and the group's icons.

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

-- The game draws a strip that runs from an empty text's left to its right as a line (owner's picture, 2026-12-31).
T.test("paper tags: an aura without a time has nothing of the tag, and no line where its time would be", function()
    local _, ns = W.load()
    for _, kind in ipairs({ "buff", "debuff" }) do
        local c = rows(ns)[kind]
        local btn = c.__groups.all.button
        local parts = c.buttons[btn]
        T.truthy(parts.paper.tag:IsVisible(), kind .. " with a time")
        rawset(parts.time, "__text", "")
        rawset(parts.cd, "__shown", false)
        T.falsy(parts.paper.tag:IsVisible(), kind)
        for _, t in ipairs({ btn:GetRegions() }) do
            local _, at = t:GetPoint(1)
            T.falsy(at == parts.time and t:IsVisible(), kind .. ": a piece as wide as the text")
        end
    end
end)

-- What a sample icon shows of its tag: its paper, its type's color over it, and its texts over both.
local function sampleTag(ns, p, kind)
    local m = p.groupLook.paper
    T.truthy(m.tag and m.tag:IsVisible(), kind .. ": the tag is seen")
    T.truthy(m.fill:IsVisible())
    near(m.fill, ns.Style.AURA.paper.color, kind)
    T.eq(m.typed:IsVisible(), kind == "debuff", kind .. ": the type's color")
    for _, fs in ipairs({ p.time, p.count }) do
        T.truthy(fs:GetParent():GetFrameLevel() > math.max(m.tag:GetFrameLevel(), m.plate:GetFrameLevel()), kind .. ": the texts stand over it")
    end
end

-- Checks every sample icon with a time in a tile's rows, and counts them by kind in seen.
local function sampleTags(ns, tile, seen)
    local set = ns.PlayerAuras.For(tile.key, tile.unit, tile.description.auraRules).Set()
    for _, kind in ipairs({ "buff", "debuff" }) do
        for _, p in ipairs(set[kind] and set[kind].icons or {}) do
            if p.time:IsVisible() and (p.time:GetText() or "") ~= "" then
                sampleTag(ns, p, kind)
                seen[kind] = (seen[kind] or 0) + 1
            end
        end
    end
end

T.test("paper tags: /dui test's party icons wear their tags, white for a buff and the type's color for a debuff", function()
    local PW = require("party_world")
    local DUI, ns = PW.Load({ solo = true })
    DUI.SetTestMode(true)
    local seen = {}
    for i = 1, 4 do sampleTags(ns, ns.Party.Sample(i), seen) end
    T.truthy(seen.buff and seen.debuff, "samples of both kinds")
    DUI.SetTestMode(false)
    PW.Clean()
end)

T.test("paper tags: /dui test's raid icons beside their tile wear them too", function()
    local RW, stub = require("raid_world"), require("stub")
    local DUI, ns = RW.Load({ raid = 10 })
    local at = ns.Raid.Editing()
    for _, kind in ipairs({ "buff", "debuff" }) do
        ns.Raid.Set(kind .. ".count", 2, at)
        ns.Raid.Set(kind .. ".timer", true, at)
        ns.Raid.Set(kind .. ".anchor", "tile", at)
    end
    DUI.SetTestMode(true)
    stub.RunTimers()
    stub.RunTickers()
    local seen = {}
    for i = 1, 20 do sampleTags(ns, ns.Raid.Sample(i), seen) end
    T.truthy(seen.debuff, "debuff samples")
    DUI.SetTestMode(false)
    RW.Clean()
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

T.test("paper tags: the stacks' plate is as wide as its number, with even room and digits a whole px high, at any size", function()
    local _, ns = W.load()
    local S = ns.Style.AURA.paper
    local px = ns.Geometry.Px(UIParent, 1)
    for _, tall in ipairs({ 16, 24, 33, 45, 60 }) do
        local btn, q = CreateFrame("Frame", nil, UIParent), {}
        btn:SetSize(tall * px, tall * px)
        q.count = btn:CreateFontString()
        ns.AuraPaper.Dress(btn, q, { icon = btn:CreateTexture(), count = q.count, w = tall * px, h = tall * px, sample = { count = 90 } },
            ns.PlayerAuras.PaperLook(function(_, d) return d end, { tagged = true, buff = true }))
        local size = select(2, q.count:GetFont()) / px
        T.near(size, math.floor(size + 0.5), 1e-4, tall .. ": whole")

        local function point(t, name)
            for i = 1, t:GetNumPoints() do
                local p, rel, _, x, y = t:GetPoint(i)
                if p == name then return rel, x / px, y / px end
            end
        end
        local high = q.paper.plate:GetHeight() / px
        local _, _, over = point(q.paper.plate, "TOPRIGHT")
        local _, ink, top = point(q.paper.plateFill, "TOPRIGHT")
        local _, right, text = point(q.count, "TOPRIGHT")
        local rel, left = point(q.paper.plateFill, "LEFT")
        T.eq(rel, q.count, tall .. ": the plate ends past the number")
        local baseline = text - ns.Style.UNIT.ascent * size
        local under = baseline - (over - high - top)
        local above = over + top - (baseline + S.digits * size)
        T.near(-left, -right, 0.05, tall .. ": as much room left as right")
        T.near(under, -right, 0.05, tall .. ": and under")
        T.near(above, under, 0.6, tall .. ": and over")
        T.truthy(under >= 0.9, tall .. ": some room")
        T.near(select(2, point(q.paper.plateInk, "LEFT")) - left, ink, 0.05, tall .. ": ink as thick on every side")
    end
end)

T.test("paper tags: a font picked in General leaves the icons' own lettering alone, and a new size or a lost face sets it", function()
    local DUI, ns = W.load()
    local c = rows(ns).debuff
    local parts = c.buttons[c.__groups.all.button]
    local n = 0
    for _, fs in ipairs({ parts.time, parts.count }) do
        local set = fs.SetFont
        fs.SetFont = function(...) n = n + 1 return set(...) end
    end
    local function pick(font)
        n = 0
        DUI:Set("general", "font", font)
        for _ = 1, 4 do require("stub").RunTimers() end
    end
    local file, size = parts.time:GetFont()
    pick("archivo")
    T.eq(n, 0, "both texts have their face")
    parts.time:SetFont("Fonts\\FRIZQT__.TTF", size, "")
    pick("expressway")
    T.eq(n, 1, "the lost one alone")
    T.eq(parts.time:GetFont(), file)
    ns.Player.Set("auras.debuffSize", ns.Player.Store()["auras.debuffSize"] * 2)
    T.near(select(2, parts.time:GetFont()), size * 2, size * 0.2, "a new size")
end)

T.test("paper tags: rows leave room for the tag, and none when no time shows", function()
    local _, ns = W.load()
    local PA, st = ns.PlayerAuras, ns.Player.Store()
    local on = PA.Plan(st, 300, 40, 0).buff
    local S = ns.Style.AURA.paper
    local d = PA.Plan(st, 300, 40, 0).debuff
    for _, r in ipairs({ on, d }) do
        T.near(r.drop, r.w * (S.tag * (1 - 2 * (S.line + S.rim)) - S.rim), 1e-6, "the tag covers the rim under the art")
    end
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
    T.truthy(asked[m.typed] and asked[m.purge])
    T.truthy(m.rim:IsShown(), "paper under it, for a buff the client gives no color")
    ns.Player.Set("auras.paperPurge", false)
    T.falsy(m.purge:IsShown())
end)

T.test("paper tags: a buff has the tag's paper round it, with a time or without, and follows its color and width", function()
    local _, ns = W.load()
    local S = ns.Style.AURA.paper
    for _, sample in ipairs({ { time = "5m" }, {} }) do
        local btn, q = CreateFrame("Frame", nil, UIParent), {}
        btn:SetSize(40, 40)
        local function dress(over)
            ns.AuraPaper.Dress(btn, q, { icon = q.icon or btn:CreateTexture(), buff = true, w = 40, h = 40, sample = sample },
                ns.PlayerAuras.PaperLook(function(key, d) return over and over[key] or d end, { tagged = true, buff = true }))
        end
        local function colored(want)
            local c = { q.paper.rim:GetVertexColor() }
            for i = 1, 3 do T.near(c[i], want[i], 1e-3) end
        end
        dress()
        T.truthy(q.paper.rim:IsShown() and q.paper.inner:IsShown(), "paper between two lines of ink")
        T.eq(q.paper.tag ~= nil, sample.time ~= nil)
        colored(S.color)
        dress({ color = { 0.1, 0.5, 0.9 } })
        colored({ 0.1, 0.5, 0.9 })
        dress({ rim = 0 })
        T.falsy(q.paper.rim:IsShown(), "none at 0")
    end
end)

T.test("paper tags: another look takes every piece off, and paper puts them on again", function()
    local _, ns = W.load()
    local c = rows(ns).buff
    local btn = c.__groups.all.button
    local p = c.buttons[btn]
    for _, look in ipairs({ "quiet", "daylight" }) do
        ns.Player.Set("auras.look", look)
        T.falsy(p.paper.on, look)
        for _, k in ipairs({ "ink", "tag", "plate" }) do T.falsy(p.paper[k]:IsShown(), look .. " " .. k) end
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
    for _, m in ipairs(icons()) do T.truthy(m.on and m.tag == nil) end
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
