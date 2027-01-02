local stub = require("stub")
require("former_look").Quiet()
local W = require("player_world")
local TW = require("target_world")

-- p2-unit-auras fix pass 1 (temp/reviews/p2-unit-auras-round1.md): the Target's halo clears the
-- health bar on a row moved over the body (B1), the dispel and purge rim has its own opacity
-- (B2), and the halo's controls show only on a page whose unit can wear one (C1).

local function level(f) return f:GetFrameLevel() end

-- The Target's aura rows on the production instance with settings o applied.
local function target(o)
    local u0 = TW.mob({ classification = "rareelite", level = 58 })
    local _, ns = TW.load({ target = u0 })
    TW.retarget(u0)
    local inst = ns.Player.Target
    for k, v in pairs(o or {}) do T.truthy(inst.Set(k, v), k) end
    return ns, inst, ns.PlayerAuras.For(inst.key, "target", "target").Set()
end

-- Every handed texture's frame stands over health level H, and the button's time and count
-- stand over it.
local function clears(btn, p, H, what)
    T.eq(level(btn) - H, 1, what .. ": the button keeps its level")
    for i, s in ipairs(p.quiet.strips) do
        T.truthy(s:IsShown(), ("%s: halo strip %d"):format(what, i))
        T.truthy(level(s:GetParent()) > H, ("%s: halo strip %d over the health fill"):format(what, i))
    end
    T.truthy(btn.__dispels and #btn.__dispels > 0, what .. ": something handed")
    for i, d in ipairs(btn.__dispels) do
        local owner = d.tex:GetParent()
        T.truthy(level(owner) > H, ("%s: handed texture %d over the health fill"):format(what, i))
        T.truthy(level(p.time:GetParent()) > level(owner), ("%s: the time over handed texture %d"):format(what, i))
        T.truthy(level(p.count:GetParent()) > level(owner), ("%s: the stacks over handed texture %d"):format(what, i))
    end
end

T.test("unit auras fix 1: the Target's halo and rims clear the health bar on a row moved over the body", function()
    local _, inst, S = target({ ["auras.buffY"] = -32 })
    local H = level(inst.Frame().health)
    local bbtn = S.buff.__groups.all.button
    local bp = S.buff.buttons[bbtn]
    T.truthy(bp.quiet.ring:IsShown(), "a buff halo")
    clears(bbtn, bp, H, "purgeable buff")
    local cure = S.debuff.__groups.cure.button
    local cp = S.debuff.buttons[cure]
    T.truthy(cp.quiet.ring:IsShown(), "the dispellable-others halo")
    clears(cure, cp, H, "dispellable debuff")
end)

T.test("unit auras fix 1: the dispel and purge rim has an opacity, from default through zero and back", function()
    local _, ns = W.load()
    local P = ns.Player
    T.eq(P.DEFAULTS["auras.quietRimAlpha"], 1)
    T.eq(P.KIND["auras.quietRimAlpha"], "appearance")
    local S = ns.PlayerAuras.Set()
    local bbtn, dbtn = S.buff.__groups.all.button, S.debuff.__groups.all.button
    local bp, dp = S.buff.buttons[bbtn], S.debuff.buttons[dbtn]
    local function rim(p) return p.quiet.rim end
    local function each(fn) fn(bbtn, bp, "buff"); fn(dbtn, dp, "debuff") end
    each(function(btn, p, what)
        T.truthy(rim(p):IsShown(), what .. ": the rim layer")
        T.near(rim(p):GetAlpha(), 1, 1e-6, what .. ": full by default")
        for _, d in ipairs(btn.__dispels) do T.eq(d.tex:GetParent(), rim(p), what .. ": handed on the rim layer") end
    end)
    T.truthy(P.Set("auras.quietRimAlpha", 0.4))
    each(function(_, p, what) T.near(rim(p):GetAlpha(), 0.4, 1e-6, what .. ": intermediate") end)
    T.truthy(P.Set("auras.quietRimAlpha", 0))
    each(function(btn, p, what)
        T.falsy(rim(p):IsShown(), what .. ": zero hides the rim")
        T.eq(#(btn.__dispels or {}), 0, what .. ": nothing handed for it")
    end)
    T.falsy(dp.edge:IsShown(), "the debuff's plain edge stays down")
    T.truthy(bp.quiet.base:IsShown(), "the graphite stays")
    T.truthy(P.Set("auras.quietRimAlpha", 0.4))
    T.truthy(P.Set("auras.look", "daylight"))
    T.falsy(rim(dp):IsShown(), "the Daylight look: no quiet rim")
    T.truthy(dp.edge:IsShown(), "the debuff edge is back")
    T.eq(dbtn.__dispels[1].tex, dp.edge, "and the client tints it")
    T.eq(dp.time:GetParent(), dp.over, "its time stays on its text layer")
    T.truthy(P.Set("auras.look", "quiet"))
    each(function(_, p, what) T.near(rim(p):GetAlpha(), 0.4, 1e-6, what .. ": the opacity survives the round trip") end)
    T.falsy(dp.edge:IsShown())
    T.truthy(P.Set("auras.quietRimAlpha", P.DEFAULTS["auras.quietRimAlpha"]))
    each(function(_, p, what) T.near(rim(p):GetAlpha(), 1, 1e-6, what .. ": reset") end)
end)

T.test("unit auras fix 1: the rim's opacity waits out a fight", function()
    local _, ns = W.load()
    local S = ns.PlayerAuras.Set()
    local dp = S.debuff.buttons[S.debuff.__groups.all.button]
    stub.EnterCombat()
    T.truthy(ns.Player.Set("auras.quietRimAlpha", 0.5))
    T.near(dp.quiet.rim:GetAlpha(), 1, 1e-6, "locked in the fight")
    stub.LeaveCombat()
    T.near(dp.quiet.rim:GetAlpha(), 0.5, 1e-6, "applied when it ends")
end)

local HALO = { "Dispel and purge halo", "Aura halo opacity", "Aura halo size (px)" }

local function labels(ns, page)
    ns.Workspace.Open(page)
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(3)
    win = ns.Workspace.Window()
    local out = {}
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            local l = type(c) == "table" and ((c.label and T.label(c)) or (c.text and c.text:GetText()))
            if l then out[l] = c end
        end
    end
    ns.Workspace.Close()
    return out
end

T.test("unit auras fix 1: the halo's controls show only where the unit can wear a halo; the rim's opacity on both", function()
    local _, ns = TW.load({ target = TW.mob() })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    local mine, theirs = labels(ns, "player"), labels(ns, "target")
    for _, l in ipairs(HALO) do
        T.isnil(mine[l], "player page: no " .. l)
        T.truthy(theirs[l], "target page: " .. l)
    end
    T.truthy(mine["Dispel and purge rim opacity"], "player page: the rim's opacity")
    T.truthy(theirs["Dispel and purge rim opacity"], "target page: the rim's opacity")
    T.truthy(ns.PlayerAuras.Halo("target"))
    T.falsy(ns.PlayerAuras.Halo(nil))
end)
