local stub = require("stub")
local W = require("player_world")
local TW = require("target_world")

-- p2-unit-auras native fix 1 (owner, 2026-12-17): the Player's buffs showed a white border and no
-- time. In game the client refused Render.AuraQuiet's move of the time and count to their text
-- layer ("forbidden aspect 'ChangeParent'"), so the dressing stopped before the graphite was
-- painted and before the time was bound. The texts are now made on their layer, and only the
-- layer's level moves.

local function level(f) return f:GetFrameLevel() end

-- An addon's SetParent, as from a plugin file.
local move = assert(loadstring("local fs, p = ...; fs:SetParent(p)", "@PenUltimateUI/Look/Render.lua"))

T.test("unit auras native 1: the client refuses a new parent inside its aura buttons, in the build and after", function()
    local c = CreateFrame("AuraContainer", nil, UIParent, "CustomAuraContainerTemplate")
    local ok, err = pcall(c.AddAuraGroup, c, "g", "HELPFUL", { initializeFrame = function(btn)
        move(btn:CreateFontString(nil, "OVERLAY"), CreateFrame("Frame", nil, btn))
    end })
    T.falsy(ok, "refused while building")
    T.truthy(tostring(err):find("ChangeParent", 1, true), tostring(err))
    local made = {}
    c:AddAuraGroup("h", "HARMFUL", { initializeFrame = function(btn)
        made.fs, made.layer = btn:CreateFontString(nil, "OVERLAY"), CreateFrame("Frame", nil, btn)
    end })
    ok, err = pcall(move, made.fs, made.layer)
    T.falsy(ok, "refused after the build")
    T.truthy(tostring(err):find("ChangeParent", 1, true), tostring(err))
end)

-- The button's texts stand on their layer, bound, over the cooldown and the rim, and nothing was
-- refused; under Quiet Helpful (daylight false) an ordinary buff's rim is graphite.
local function whole(ns, btn, p, what, daylight)
    local Q = ns.Style.AURA.quiet
    T.eq(stub.parentRefusals, 0, what .. ": no refused parent")
    T.truthy(p.over, what .. ": a text layer")
    T.eq(p.time:GetParent(), p.over, what .. ": the time on its layer")
    T.eq(p.count:GetParent(), p.over, what .. ": the stacks on their layer")
    T.eq(btn.__time, p.time, what .. ": the client writes the time")
    T.eq(btn.__count, p.count, what .. ": the client writes the stacks")
    T.truthy(level(p.over) > level(p.cd), what .. ": the texts over the sweep")
    if p.quiet then T.truthy(level(p.over) > level(p.quiet.rim), what .. ": the texts over the rim") end
    if not daylight and p.quiet and p.quiet.base then
        local r, g, b = p.quiet.base:GetVertexColor()
        T.near(r, Q.edge[1], 1e-6, what .. ": graphite, not white")
        T.near(g, Q.edge[2], 1e-6)
        T.near(b, Q.edge[3], 1e-6)
        T.truthy(p.quiet.base:IsShown(), what .. ": the graphite shows")
    end
end

local function each(S, fn)
    for _, kind in ipairs({ "buff", "debuff" }) do
        for key, g in pairs(S[kind].__groups) do
            T.truthy(g.button, ("%s %s: the client built its buttons"):format(kind, key))
            for _, btn in ipairs(g.buttons) do fn(btn, S[kind].buttons[btn], kind .. " " .. key) end
        end
    end
end

T.test("unit auras native 1: the Player's buttons build whole: graphite rim, bound time over the sweep", function()
    local _, ns = W.load()
    local S = ns.PlayerAuras.Set()
    each(S, function(btn, p, what) whole(ns, btn, p, what) end)
end)

T.test("unit auras native 1: the Target's buttons, halo groups included, build whole", function()
    local u0 = TW.mob({ classification = "rareelite", level = 58 })
    local _, ns = TW.load({ target = u0 })
    TW.retarget(u0)
    local S = ns.PlayerAuras.For(ns.Player.Target.key, "target", "target").Set()
    each(S, function(btn, p, what) whole(ns, btn, p, what) end)
end)

T.test("unit auras native 1: switching the look moves no text; the time stays bound over the sweep", function()
    local _, ns = W.load()
    local S = ns.PlayerAuras.Set()
    for _, look in ipairs({ "daylight", "quiet", "daylight", "quiet" }) do
        T.truthy(ns.Player.Set("auras.look", look), look)
        each(S, function(btn, p, what) whole(ns, btn, p, look .. ", " .. what, look == "daylight") end)
    end
end)

T.test("unit auras native 1: a button built under the Daylight UI look builds whole too", function()
    local _, ns = W.load({ on = false })
    T.truthy(ns.Player.Set("auras.look", "daylight"))
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    local S = ns.PlayerAuras.Set()
    T.isnil(S.buff.buttons[S.buff.__groups.all.button].quiet, "built under the Daylight UI look")
    each(S, function(btn, p, what) whole(ns, btn, p, "daylight, " .. what, true) end)
end)
