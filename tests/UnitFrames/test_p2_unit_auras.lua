local stub = require("stub")
require("former_look").Quiet()
local W = require("player_world")
local load = W.load

-- Study 041-B R1 B Quiet Helpful on the Player and Target aura rows (docs/tasks/p2-unit-auras.yaml):
-- graphite ordinary buffs, client-tinted harmful and purgeable rims and halo, shadow, cream ink,
-- a warm expiring time; "daylight" restores the earlier look; placement never moves.

-- A client color curve and the duration binding, as the game's C_CurveUtil gives them.
local function curves()
    _G.C_CurveUtil = { CreateColorCurve = function()
        local c = { points = {} }
        function c:SetType(t) self.type = t end
        function c:AddPoint(x, col) self.points[#self.points + 1] = { x, col } end
        return c
    end }
    Enum.DurationTextBindingProperty = { RemainingDuration = 1 }
end

local function npc()
    return { name = "Kobold Miner", class = "WARRIOR", isPlayer = false, health = 40, maxHealth = 100, pct = 40,
        power = 10, maxPower = 100, powerType = 1, powerToken = "RAGE", level = 12, guid = "Creature-0-1-1-1-1-0000TEST" }
end

local function rgb(t) local r, g, b = t:GetVertexColor(); return { r, g, b } end
local function near(a, b, msg)
    for i = 1, 3 do T.near(a[i], b[i], 1e-6, msg) end
end

-- The handed textures of btn by their options: { harmful = n, helpful = n, stealable = n }.
local function handed(btn)
    local out = { harmful = 0, helpful = 0, stealable = 0, all = 0 }
    for _, d in ipairs(btn.__dispels or {}) do
        out.all = out.all + 1
        if d.opts.showWhenHarmful then out.harmful = out.harmful + 1 end
        if d.opts.showWhenHelpful then out.helpful = out.helpful + 1 end
        if d.opts.stealableFilter == Enum.CustomAuraButtonDispelTypeStealableFilter.Stealable then
            out.stealable = out.stealable + 1
        end
    end
    return out
end

local function set(ns) return ns.PlayerAuras.Set() end
local function parts(c, btn) return c.buttons[btn] end

T.test("unit auras: Quiet Helpful is the curated look; an ordinary buff's rim is graphite and the client tints a purgeable one", function()
    local _, ns = load()
    local Q = ns.Style.AURA.quiet
    T.eq(ns.Player.DEFAULTS["auras.look"], "quiet")
    local b = set(ns).buff
    local btn = b.__groups.all.button
    local p = parts(b, btn)
    T.truthy(p.quiet, "the quiet layers are built")
    near(rgb(p.quiet.base), Q.edge, "graphite #343e40")
    T.truthy(p.quiet.base:IsShown())
    local h = handed(btn)
    T.eq(h.helpful, 4, "the buff rim's four strips handed to the client")
    T.eq(h.stealable, 4, "shown only on a buff the client marks purgeable or stealable")
    T.eq(h.harmful, 0)
    T.eq(btn.__dispels[1].tex, p.quiet.rims[1])
    T.falsy(p.outline and p.outline[1]:IsShown(), "no Daylight UI outline under the quiet look")
end)

T.test("unit auras: a debuff's rim stays the client's dispel tint; the shadow and cream ink are drawn", function()
    local _, ns = load()
    local Q = ns.Style.AURA.quiet
    local d = set(ns).debuff
    local btn = d.__groups.all.button
    local p = parts(d, btn)
    local h = handed(btn)
    T.eq(h.harmful, 4, "the debuff rim's four strips")
    T.eq(h.helpful, 0)
    T.isnil(p.quiet.base, "no graphite under a debuff")
    T.falsy(p.edge:IsShown(), "the quiet rim stands for the debuff's edge")
    T.eq(btn.__dispels[1].tex, p.quiet.rims[1], "tinted by the client")
    T.truthy(p.quiet.shadow:IsShown())
    local r, g, bl, a = p.quiet.shadow:GetVertexColor()
    near({ r, g, bl }, Q.shadowColor)
    T.near(a, Q.shadowAlpha, 1e-6)
    local tr, tg, tb = p.time:GetTextColor()
    near({ tr, tg, tb }, Q.ink, "cream time")
    local cr, cg, cb = p.count:GetTextColor()
    near({ cr, cg, cb }, Q.ink, "cream stacks")
    T.eq(select(3, p.time:GetFont()), "OUTLINE")
    T.isnil(p.quiet.ring, "no halo on the player's rows")
end)

T.test("unit auras: the Target's purgeable buffs and dispellable-others debuffs take the halo, handed to the client", function()
    local _, ns = load({ before = function() stub.units.target = npc() end })
    local store = {}
    local inst = ns.Player.New({ unit = "target", key = "target.quiet", description = ns.Player.UNITS.target,
        store = function() return store end, auras = true })
    inst.Start(UIParent)
    local S = ns.PlayerAuras.For("target.quiet", "target", "target").Set()
    local bbtn = S.buff.__groups.all.button
    local bp = parts(S.buff, bbtn)
    T.truthy(bp.quiet.ring:IsShown(), "a buff halo")
    T.eq(handed(bbtn).stealable, 8, "the rim's and the halo's four strips, purgeable buffs only")
    T.near(bp.quiet.ring:GetAlpha(), ns.Style.AURA.quiet.haloAlpha, 1e-6, "its opacity is the layer's")
    local cure = S.debuff.__groups.cure
    T.truthy(cure, "the dispellable-others group")
    local cp = parts(S.debuff, cure.button)
    T.truthy(cp.quiet.ring:IsShown())
    T.eq(handed(cure.button).harmful, 8, "rim and halo")
    local mine = S.debuff.__groups.mine.button
    T.isnil(parts(S.debuff, mine).quiet.ring, "your own debuffs take no halo")
    T.truthy(inst.Set("auras.quietHalo", false))
    T.falsy(bp.quiet.ring:IsShown(), "the halo switch")
    T.eq(handed(bbtn).all, 4, "only the rim stays handed")
    inst.Stop()
end)

T.test("unit auras: the time warms in its last seconds through a client curve, never a read of the aura", function()
    local _, ns = load({ before = curves })
    local Q = ns.Style.AURA.quiet
    local btn = set(ns).debuff.__groups.all.button
    local o = btn.__timeOpts
    T.truthy(o and o.textColor, "a color binding")
    T.eq(o.textColor.property, Enum.DurationTextBindingProperty.RemainingDuration)
    local pts = o.textColor.curve.points
    T.eq(pts[#pts - 1][1], Q.warnAt, "warm up to the threshold")
    T.near(pts[1][2].r, Q.warn[1], 1e-6)
    T.near(pts[#pts][2].r, Q.ink[1], 1e-6, "the ink after it")
    T.truthy(ns.Player.Set("auras.quietExpire", false))
    T.isnil(btn.__timeOpts and btn.__timeOpts.textColor, "off: no curve")
end)

T.test("unit auras: Daylight UI's look is a setting and restores the earlier look on built buttons", function()
    local _, ns = load()
    local S = set(ns)
    local bbtn, dbtn = S.buff.__groups.all.button, S.debuff.__groups.all.button
    local bp, dp = parts(S.buff, bbtn), parts(S.debuff, dbtn)
    T.truthy(ns.Player.Set("auras.look", "daylight"))
    T.falsy(bp.quiet.shadow:IsShown(), "the quiet layers stand down")
    T.falsy(bp.quiet.base:IsShown())
    T.falsy(bp.quiet.rim:IsShown())
    T.truthy(bp.outline and bp.outline[1]:IsShown(), "the plain buff outline is back")
    T.eq(handed(bbtn).all, 0, "nothing of the buff's left with the client")
    T.truthy(dp.edge:IsShown(), "the debuff edge is back")
    T.eq(handed(dbtn).harmful, 1, "and the client tints it")
    T.eq(select(3, dp.time:GetFont()), "", "no outline")
    local cr, cg, cb = dp.count:GetTextColor()
    near({ cr, cg, cb }, { 1, 1, 1 }, "white stacks")
    T.eq(ns.Player.KIND["auras.look"], "appearance", "Reset to Preset puts the look back")
    T.truthy(ns.Player.Set("auras.look", "quiet"))
    T.truthy(bp.quiet.base:IsShown(), "and back again")
    T.eq(handed(bbtn).all, 4)
end)

T.test("unit auras: a look change waits for restrictions to lift, then reaches built buttons", function()
    local _, ns = load()
    local b = set(ns).buff
    local btn = b.__groups.all.button
    local p = parts(b, btn)
    stub.EnterCombat()
    T.truthy(ns.Player.Set("auras.quietEdge", { 1, 0, 0 }))
    T.truthy(ns.Player.Set("auras.quietEdgeAlpha", 0.5))
    near(rgb(p.quiet.base), ns.Style.AURA.quiet.edge, "locked in the fight")
    stub.LeaveCombat()
    near(rgb(p.quiet.base), { 1, 0, 0 }, "applied when it ends")
    T.near(select(4, p.quiet.base:GetVertexColor()), 0.5, 1e-6)
end)

T.test("unit auras: the look never moves a row; placement, sizes and counts are the native settings", function()
    local _, ns = load()
    local S = set(ns)
    local before = { S.debuff.__lineSize, S.buff.__lineSize, S.debuff.__groups.all.max, S.buff.__groups.all.max,
        S.debuff.__groups.all.button:GetWidth(), S.buff.__groups.all.button:GetHeight() }
    local function boxes() return ns.PlayerAuras.Boxes(S.plan) end
    local was = boxes()
    T.truthy(ns.Player.Set("auras.look", "daylight"))
    T.truthy(ns.Player.Set("auras.look", "quiet"))
    T.truthy(ns.Player.Set("auras.quietHaloPx", 6))
    T.truthy(ns.Player.Set("auras.quietShadowPx", 8))
    local now = { S.debuff.__lineSize, S.buff.__lineSize, S.debuff.__groups.all.max, S.buff.__groups.all.max,
        S.debuff.__groups.all.button:GetWidth(), S.buff.__groups.all.button:GetHeight() }
    for i = 1, #before do T.eq(now[i], before[i]) end
    local is = boxes()
    for _, k in ipairs({ "buff", "debuff" }) do
        for _, f in ipairs({ "x", "y", "w", "h" }) do T.eq(is[k][f], was[k][f], k .. "." .. f) end
    end
end)

T.test("unit auras: every quiet layer has its controls on the Player and Target pages", function()
    local src = assert(io.open(require("pu_harness").ROOT .. "Settings/WorkspacePlayer.lua", "rb")):read("*a")
    for _, key in ipairs({ "auras.look", "auras.quietEdge", "auras.quietEdgeAlpha",
        "auras.quietHalo", "auras.quietHaloAlpha", "auras.quietHaloPx", "auras.quietShadow", "auras.quietShadowColor",
        "auras.quietShadowAlpha", "auras.quietShadowPx", "auras.quietInk", "auras.quietInkAlpha", "auras.quietOutline",
        "auras.quietExpire", "auras.quietWarn", "auras.quietWarnAt" }) do
        T.truthy(src:find('"' .. key .. '"', 1, true), key)
    end
end)
