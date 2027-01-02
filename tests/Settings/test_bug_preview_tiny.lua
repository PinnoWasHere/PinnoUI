local stub = require("stub")
local drawn = require("drawn")
local clip = require("chat_clip")

-- The Player preview at the owner's settings (docs/tasks/bug-preview-tiny.yaml). In game at
-- 5120x1440, UI scale 0.64, it drew at about 0.47 and off center, so the fit measured about 560
-- px past its right side that it does not draw. Here, with the client's GetLeft, GetRight,
-- GetTop and GetBottom solved from anchors, text and each bar's value, it measures what it
-- draws and stays at scale 1, centered. The last two tests reproduce the in-game measure with a
-- fill rect read before the client draws.

-- profileData.Pinno.modules.PenUltimateUI.instances.player, as saved 2026-12-20.
local OWNER = 
{
    ["adopted"] = {
        ["bigNumber"] = true,
        ["cast.at"] = "below",
        ["cast.height"] = 17,
        ["cast.motion"] = "embers",
        ["cast.width"] = 154,
        ["castFade"] = {
            ["alpha"] = 0,
            ["delay"] = 4.5,
            ["mode"] = "never",
            ["mouseover"] = true,
            ["opacity"] = 1,
            ["target"] = true,
            ["targetEnemy"] = false,
        },
        ["fade"] = {
            ["alpha"] = 0,
            ["delay"] = 4.5,
            ["fullHealth"] = false,
            ["fullMana"] = false,
            ["mode"] = "never",
            ["mouseover"] = true,
            ["opacity"] = 1,
            ["target"] = true,
            ["targetEnemy"] = false,
        },
        ["h"] = 33.333333184322,
        ["health.custom"] = {
            [1] = 0,
            [2] = 0.54509806632996,
            [3] = 1,
        },
        ["health.source"] = "custom",
        ["healthText"] = "value",
        ["hideFullHealth"] = false,
        ["hideFullPower"] = true,
        ["levelColor"] = "white",
        ["name.size"] = 22,
        ["name.source"] = "neutral",
        ["nameLimitLen"] = 7,
        ["percentSign"] = true,
        ["powerAt"] = "inside",
        ["powerFade"] = {
            ["alpha"] = 0,
            ["delay"] = 4.5,
            ["empty"] = false,
            ["full"] = false,
            ["mode"] = "always",
            ["mouseover"] = true,
            ["opacity"] = 1,
            ["target"] = true,
            ["targetEnemy"] = false,
        },
        ["powerFormat"] = "percent",
        ["powerHeight"] = 10,
        ["powerOwnFade"] = false,
        ["powerPercentSign"] = true,
        ["powerWidth"] = 455,
        ["regenSweep"] = "on",
        ["regenTicks"] = false,
        ["showLevel"] = false,
        ["showName"] = true,
        ["showPercent"] = true,
        ["showPowerText"] = true,
        ["swing.attach"] = true,
        ["swing.height"] = 10,
        ["swing.off"] = false,
        ["swing.ranged"] = false,
        ["swing.visibility"] = "always",
        ["swing.width"] = 153,
        ["swingFade"] = {
            ["alpha"] = 0,
            ["delay"] = 4.5,
            ["mode"] = "never",
            ["mouseover"] = true,
            ["opacity"] = 1,
            ["target"] = true,
            ["targetEnemy"] = false,
        },
        ["t1.kind2"] = "none",
        ["t1.show"] = false,
        ["w"] = 290,
    },
    ["amount.align"] = "LEFT",
    ["amount.alpha"] = 1,
    ["amount.custom"] = {
        [1] = 0.89803921568627,
        [2] = 0.83921568627451,
        [3] = 0.72549019607843,
    },
    ["amount.dark"] = 0.78,
    ["amount.font"] = "pinlineNumbers",
    ["amount.outline"] = "",
    ["amount.shadow"] = true,
    ["amount.shadowAlpha"] = 0.6,
    ["amount.size"] = 12,
    ["amount.source"] = "classdark",
    ["amount.x"] = -21,
    ["amount.y"] = -28,
    ["architecture"] = "v2",
    ["auras.buffSpot"] = "above",
    ["auras.maxBuffs"] = 0,
    ["bloom.size"] = 17,
    ["bloom.strength"] = 100,
    ["border.color"] = {
        [1] = 0.058823529630899,
        [2] = 0.070588238537312,
        [3] = 0.074509806931019,
    },
    ["castAdopted"] = true,
    ["castFade"] = {
        ["alpha"] = 0,
        ["delay"] = 4.5,
        ["mode"] = "never",
        ["mouseover"] = true,
        ["opacity"] = 1,
        ["target"] = true,
        ["targetEnemy"] = false,
    },
    ["castHome"] = {
        ["x"] = -156.66667016844,
        ["y"] = -230.83333849286,
    },
    ["combatStyle"] = "sword",
    ["fade"] = {
        ["alpha"] = 0,
        ["delay"] = 4.5,
        ["fullHealth"] = false,
        ["fullMana"] = false,
        ["mode"] = "never",
        ["mouseover"] = true,
        ["opacity"] = 1,
        ["target"] = true,
        ["targetEnemy"] = false,
    },
    ["handColorsAdopted"] = true,
    ["health.alpha"] = 1,
    ["health.both1"] = {
        [1] = 0.10588235294118,
        [2] = 0.12549019607843,
        [3] = 0.12941176470588,
    },
    ["health.custom2"] = {
        [1] = 0,
        [2] = 0.2352941185236,
        [3] = 0.85098040103912,
    },
    ["home"] = {
        ["x"] = -225.00000502914,
        ["y"] = -205.00000458211,
    },
    ["identity.kind"] = "underline",
    ["inherited"] = true,
    ["lookAdopted"] = true,
    ["motionAdopted"] = true,
    ["name.outline"] = "",
    ["name.shadow"] = true,
    ["percent.dark"] = 0.78,
    ["percent.shadow"] = true,
    ["percent.shadowAlpha"] = 0.6,
    ["power.bridge.alpha"] = 0.55,
    ["power.bridge.on"] = true,
    ["power.glow.strength"] = 75,
    ["power.innerGlow.on"] = true,
    ["power.inset.on"] = false,
    ["power.litEdge.on"] = false,
    ["power.look"] = "E",
    ["power.shadow.spread"] = 1,
    ["powerFade"] = {
        ["alpha"] = 0,
        ["delay"] = 4.5,
        ["empty"] = false,
        ["full"] = false,
        ["mode"] = "never",
        ["mouseover"] = true,
        ["opacity"] = 1,
        ["target"] = true,
        ["targetEnemy"] = false,
    },
    ["powerHome"] = {
        ["x"] = -293.33333988984,
        ["y"] = -230.83333849286,
    },
    ["preset"] = "class",
    ["rail.flip"] = true,
    ["rail.well.on"] = true,
    ["regenSweep"] = "on",
    ["regenTicks"] = false,
    ["schema"] = 12,
    ["shadow.size"] = 8.75,
    ["showClassLabel"] = false,
    ["showLevel"] = false,
    ["showPowerText"] = false,
    ["signalsAdopted"] = true,
    ["sizeRule"] = 3,
    ["swing.cut"] = 4,
    ["swing.look"] = "joined",
    ["swing.reverse"] = false,
    ["swing.visibility"] = "swinging",
    ["swingAdopted"] = true,
    ["swingFade"] = {
        ["alpha"] = 0,
        ["delay"] = 4.5,
        ["mode"] = "never",
        ["mouseover"] = true,
        ["opacity"] = 1,
        ["target"] = true,
        ["targetEnemy"] = false,
    },
    ["swingHome"] = {
        ["x"] = -156.66667016844,
        ["y"] = -232.50000519678,
    },
    ["swingLabel.outline"] = "",
    ["swingLabel.shadow"] = true,
    ["swingLabel.size"] = 9,
    ["swingMain.detach"] = false,
    ["swingMain.iconSize"] = 28.5,
    ["swingMain.thickness"] = 5,
    ["swingMainHome"] = {
        ["x"] = 0,
        ["y"] = -471,
    },
    ["swingOff.thickness"] = 5,
    ["swingOffHome"] = {
        ["x"] = 0,
        ["y"] = -495,
    },
    ["swingRanged.thickness"] = 5,
    ["swingRangedHome"] = {
        ["x"] = 0,
        ["y"] = -519,
    },
    ["swingTime.shadow"] = true,
    ["swingTime.size"] = 9,
    ["t1.show"] = false,
    ["tint.on"] = false,
}

local function copy(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = copy(v) end
    return c
end

-- Runs fn with the client's edges on every widget: solved from anchors (chat_clip) and a
-- string's text (drawn.own), and a bar's fill texture sized by its value, as the client sizes it.
local function measured(fn)
    local W = stub.Widget
    local keep, screen = { W.GetLeft, W.GetRight, W.GetTop, W.GetBottom }, clip.Screen
    clip.Screen = function(f, depth)
        local bar = f.GetParent and f:GetParent()
        if #(rawget(f, "__points") or {}) == 0 and bar and rawget(bar, "__fill") == f then
            local l, r, t, b = screen(bar, (depth or 0) + 1)
            local lo, hi, v = bar.__min or 0, bar.__max or 1, bar.__value or 0
            if not l or type(v) ~= "number" or type(lo) ~= "number" or type(hi) ~= "number" then return nil end
            local k = hi > lo and math.max(0, math.min(1, (v - lo) / (hi - lo))) or 0
            if bar:GetOrientation() == "VERTICAL" then
                if bar.__reverse then return l, r, t, t - (t - b) * k end
                return l, r, b + (t - b) * k, b
            end
            if bar.__reverse then return r - (r - l) * k, r, t, b end
            return l, l + (r - l) * k, t, b
        end
        return screen(f, depth)
    end
    local function edge(key)
        return function(self)
            local s = drawn.own(self)
            if not s then return nil end
            return s[key] / (self:GetEffectiveScale() or 1)
        end
    end
    W.GetLeft, W.GetRight, W.GetTop, W.GetBottom = edge("l"), edge("r"), edge("t"), edge("b")
    local ok, err = pcall(fn)
    W.GetLeft, W.GetRight, W.GetTop, W.GetBottom = keep[1], keep[2], keep[3], keep[4]
    clip.Screen = screen
    if not ok then error(err, 0) end
end

local function load()
    local _, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = { name = "Pinno", class = "ROGUE", isPlayer = true, health = 620, maxHealth = 1000,
            pct = 62, power = 50, maxPower = 100, powerType = 3, powerToken = "ENERGY", guid = "Player-1-0000TEST",
            level = 22 } })
        stub.SetScreen(5120, 1440, 0.64)
        stub.swing.speeds = { 2.6, 0, 0 }
    end })
    stub.FireEvent("PLAYER_LOGIN")
    ns.mod.db.instances = ns.mod.db.instances or {}
    ns.mod.db.instances.player = copy(OWNER)
    ns.mod.db.instances.player["eyes.on"] = false     -- the open eye panel is taller than the preview's box (test_p3_preview_scale.lua)
    ns.mod.db.player.enabled = true
    ns.mod.db.portraits.enabled = true
    ns.Player.Apply()
    stub.RunTimers()
    return ns
end

T.test("preview tiny: the Player at the owner's settings draws at scale 1, centered, at 1440 and UI scale 0.64", function()
    local ns = load()
    measured(function()
        for _, step in ipairs({ "open", "laid out again" }) do
            if step == "open" then ns.Workspace.Open("player") else ns.Workspace.Layout() end
            local win = ns.Workspace.Window()
            T.eq(win.specimen:GetScale(), 1, step .. ": scale 1")
            local f = ns.WorkspacePlayer.Preview().Frame().frame
            local G = ns.Geometry
            local wl, wr = G.ScreenRect(win.specimen)
            local l, r = G.Drawn(f)
            T.truthy(math.abs((l - wl) - (wr - r)) <= 1.01, ("%s: centered, %.1f left and %.1f right"):format(step,
                l - wl, wr - r))
        end
        ns.Workspace.Close()
    end)
end)

T.test("preview tiny: art past the mask that cuts it is not measured", function()
    local ns = load()
    measured(function()
        local f = CreateFrame("Frame", nil, UIParent)
        f:SetSize(100, 20)
        f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 200, -200)
        local art, mask = f:CreateTexture(), f:CreateMaskTexture()
        art:SetTexture("Interface\\Buttons\\WHITE8X8")
        art:SetAllPoints(f)
        mask:SetSize(40, 20)
        mask:SetPoint("TOPLEFT", f, "TOPLEFT", 30, 0)
        art:AddMaskTexture(mask)
        local G = ns.Geometry
        local fl, fr = G.ScreenRect(f)
        local l, r = G.Drawn(f)
        T.near(l, fl, 1e-6, "a mask that only shapes an end leaves the art whole")
        T.near(r, fr, 1e-6)
        mask.bounds = true
        local ml, mr = G.ScreenRect(mask)
        l, r = G.Drawn(f)
        T.near(l, ml, 1e-6, "a mask that hides all outside itself cuts it")
        T.near(r, mr, 1e-6)
    end)
end)

-- /pld settings changes a setting on each frame, as a slider dragged back and forth does: the preview grows back as the
-- value falls, and the next large value comes before that size was measured.
T.test("preview tiny: a large value set while the preview grows back does not keep it small", function()
    local ns = load()
    measured(function()
        local WS = ns.Workspace
        WS.Open("general")
        for i, label in ipairs(WS.TabLabels("general")) do if label == "Cast bars" then WS.SelectTab(i) end end
        for _ = 1, 8 do stub.RunTimers() end
        local world, size = WS.Window().world, nil
        for _, row in ipairs(WS.Window().page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if c and c.o.label == "Spell name size" then size = c.o end
            end
        end
        local was, whole = size.get(), world.f
        size.set(size.max)
        for _ = 1, 8 do stub.RunTimers() end
        T.truthy(world.f < whole - 0.02, "the largest value makes it smaller: " .. world.f)
        for _ = 1, 3 do
            size.set(was)
            stub.RunTimersOnce()
            size.set(size.max)
            for _ = 1, 8 do stub.RunTimers() end
        end
        size.set(was)
        for _ = 1, 8 do stub.RunTimers() end
        T.near(world.f, whole, 0.01, "back at its size")
        WS.Close()
    end)
end)

-- == A rect read before the client draws (docs/tasks/bug-preview-tiny-fix.yaml) ==
--
-- In game (preview-fit probe, 2026-12-20) the fit kept a right overhang of 734.49 px at scale 1
-- while the Player drew 25 px past its body, and the loop ended unsettled (fit 0.404, world
-- 0.403). A bar's fill is sized by the client when it draws, so its rect and everything anchored
-- to it (the text split's clips, the heal and absorb bars) can read wrong in the same pass that
-- laid them out. Here the health fill reads 734.49 px past the frame's far side until the client
-- draws the frame: past its right for the Player, past its left for the mirrored Target. The fit
-- measures what is drawn, so it keeps the true overhang and stays at 1, centered.

local OVER = 734.49

-- Runs fn with the health fill of the frame frameOf() names reading OVER px past side ("r" or
-- "l") while early() holds.
local function early(ns, win, frameOf, side, before, fn)
    local W = stub.Widget
    local keepL, keepR = W.GetLeft, W.GetRight
    local G = ns.Geometry
    local function past(self, key, solved)
        if not before() then return solved end
        local f = frameOf()
        if not (f and self == f.health:GetStatusBarTexture()) then return solved end
        local rl, rr = G.ScreenRect(f.frame)
        if not rl then return solved end
        local k = win().specimen:GetScale() * OVER
        local u = G.Px(self, 1)
        if key == "r" and side == "r" then return (rr + k) * u end
        if key == "l" and side == "l" then return (rl - k) * u end
        return solved
    end
    W.GetLeft = function(self) return past(self, "l", keepL(self)) end
    W.GetRight = function(self) return past(self, "r", keepR(self)) end
    local ok, err = pcall(fn)
    W.GetLeft, W.GetRight = keepL, keepR
    if not ok then error(err, 0) end
end

-- expect: the scale a clean run reaches, so the misread run is held to the same one.
local function settled(ns, page, frameOf, side, expect)
    local win = ns.Workspace.Window
    local drawing = false
    early(ns, win, frameOf, side, function() return drawing end, function()
        for _, step in ipairs({ "open", "laid out again" }) do
            drawing = true
            if step == "open" then ns.Workspace.Open(page) else ns.Workspace.Layout() end

            -- The client draws the frame, then the next frame's timers run.

            drawing = false
            stub.RunTimers()
            local w = win()
            local f = frameOf().frame
            local G = ns.Geometry
            local wl, wr = G.ScreenRect(w.specimen)
            local l, r = G.Drawn(f)
            local bl, br = G.ScreenRect(f)
            local fit = w.fits[w.pageTab.specimen]
            local o = fit.over[f:GetParent():GetParent()]   -- the stage's host
            local what = ("%s %s"):format(page, step)
            T.truthy(o, what .. ": measured")

            -- An icon past the body is laid on whole px at each scale the fit tries, so the one kept may be a part of a px off.

            T.near(o.r, (r - br) / fit.f, 0.5, what .. ": the right overhang kept is the one drawn")
            T.near(o.l, (bl - l) / fit.f, 0.5, what .. ": the left overhang kept is the one drawn")
            T.near(w.specimen:GetScale(), expect, 0.02, what .. (": scale %.2f, or the hair less a wide comic frame needs, never the misread fill's"):format(expect))
            T.eq(fit.f, fit.scale, what .. ": the fit's scale is the world's")
            T.truthy(math.abs((l - wl) - (wr - r)) <= 1.01, ("%s: centered, %.1f left and %.1f right"):format(what,
                l - wl, wr - r))
        end
        ns.Workspace.Close()
    end)
end

T.test("preview tiny: a fill read before the client draws never sets the Player's right overhang", function()
    local ns = load()
    measured(function()
        settled(ns, "player", function() local p = ns.WorkspacePlayer.Preview(); return p and p.Frame() end, "r", 1)
    end)
end)

T.test("preview tiny: a fill read before the client draws never sets the Target's left overhang", function()
    local ns = load()
    ns.mod.db.target = ns.mod.db.target or {}
    ns.mod.db.target.enabled = true
    ns.Player.Target.Apply()
    ns.Player.Target.Set("eyes.on", false)
    -- The full rows over the frame are taller than the world.
    ns.Player.Target.Set("auras.buffs", false)
    ns.Player.Target.Set("auras.debuffs", false)
    stub.RunTimers()
    measured(function()
        settled(ns, "target", function() local p = ns.WorkspacePlayer.Target.Preview(); return p and p.Frame() end, "l", 1)
    end)
end)
