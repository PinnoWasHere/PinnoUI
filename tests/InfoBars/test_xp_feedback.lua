local stub = require("stub")
local H = require("pu_harness")

-- What the experience bar says beyond its fill (PenUltimateUI/InfoBars/XPFeedback.lua, docs/tasks/xp-feedback.yaml), on the real
-- pinned Daylight UI info panel: "+N", the flash, the light on a level up, the turn to a faction, the tooltip, and
-- that none of it moves a value back or runs at rest.

local world, faction    -- the game's experience, and the watched faction or nil

local function game(o)
    world = { xp = 600, max = 1000, level = 52, rested = 200 }
    for k, v in pairs(o or {}) do world[k] = v end
    _G.UnitXP = function() return world.xp end
    _G.UnitXPMax = function() return world.max end
    _G.GetXPExhaustion = function() return world.rested end
    _G.UnitLevel = function() return world.level end
    _G.GetMaxPlayerLevel = function() return 60 end
    _G.IsPlayerAtEffectiveMaxLevel = function() return world.level >= 60 end
    _G.C_QuestLog = {
        GetNumQuestLogEntries = function() return 3, 3 end,
        GetInfo = function(i) return { questID = i, isHeader = false } end,
        IsComplete = function(id) return id < 3 end,
        ReadyForTurnIn = function() return false end,
        IsFailed = function() return false end,
    }
    _G.GetQuestLogRewardXP = function() return 75 end
    faction = nil
    _G.C_Reputation = { GetWatchedFactionData = function() return faction end }
    _G.FACTION_BAR_COLORS = { [5] = { r = 0, g = 0.6, b = 0.1 }, [6] = { r = 0, g = 0.7, b = 0.4 } }
end

local function watched(at, reaction, name)
    faction = { name = name or "Stormwind", reaction = reaction or 5, currentReactionThreshold = 3000, nextReactionThreshold = 9000,
        currentStanding = 3000 + at }
end

local function load(o)
    game(o)
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, before = function()
        _G.GameTooltip = CreateFrame("GameTooltip", "GameTooltip", UIParent)
    end })
    ns.XPBar.DEFAULTS.look = "current"
    ns.XPBar.Layout()
    return DUI, ns, ns.XPBar.Bar()
end

local function frame(dt)
    stub.Advance(dt or 1 / 60)
    for _, d in ipairs(H.OnUpdateFrames()) do
        if d.frame.__scripts.OnUpdate == d.fn then d.fn(d.frame, dt or 1 / 60) end
    end
end

local function pass(seconds)
    for _ = 1, math.floor(seconds * 60 + 0.5) do frame() end
end

local function change(event, o)
    for k, v in pairs(o or {}) do world[k] = v end
    stub.FireEvent(event)
    frame()
    frame()
end

local function piece(b, where, key)
    local t = b.fx.views[where].jk[key]
    return t and t:IsVisible() and t or nil
end
-- A piece's width and height in px, as Render.Execute placed it.
local function across(b, where, t)
    local at = b.fx.views[where].last[t]
    return at.w, at.h
end
local function number(b) return b.fx.text and b.fx.text:IsVisible() and b.fx.text:GetText() or nil end
local function idle(b) return not b.fx.driver:IsShown() and b.frame:GetScript("OnUpdate") == nil end

-- The tooltip as the player reads it: each line's text, what fills it being fill().
local function read(fill)
    local out = {}
    local tip = _G.GameTooltip
    local add, double, clear = tip.AddLine, tip.AddDoubleLine, tip.ClearLines
    tip.AddLine = function(_, text) out[#out + 1] = tostring(text) end
    tip.AddDoubleLine = function(_, l, r) out[#out + 1] = l .. " | " .. r end
    fill()
    tip.AddLine, tip.AddDoubleLine, tip.ClearLines = add, double, clear
    return table.concat(out, "\n")
end

T.test("xp feedback: a gain shows +N and flashes the gained part, for Daylight UI's times, then nothing runs", function()
    local DUI, ns, b = load()
    local theirs = stub.infopanel.XPGain
    T.eq(ns.XPFeedback.RISE, theirs.RISE_TIME, "the climb's time")
    T.eq(ns.XPFeedback.CLIMB, theirs.RISE, "and way")
    T.eq(ns.XPFeedback.REP_HOLD, stub.infopanel.XP.REP_HOLD, "the turn's hold")
    T.eq(ns.XPFeedback.REP_SWEEP, stub.infopanel.XP.REP_SWEEP.dur, "the light's time")
    T.isnil(number(b), "nothing at login")
    T.truthy(idle(b), "nothing runs at rest")
    change("PLAYER_XP_UPDATE", { xp = 700 })
    T.eq(number(b), "+100")
    local flash = piece(b, "under", "flash")
    T.truthy(flash, "the flash is drawn")
    T.near((across(b, "under", flash)), b.w * 0.1, 1.01, "as wide as the gain")
    pass(DUI.Motion.SLOW + 0.05)
    T.isnil(piece(b, "under", "flash"), "gone after Daylight UI's slow time")
    change("PLAYER_XP_UPDATE", { xp = 750 })
    T.eq(number(b), "+150", "a second gain adds up")
    pass(1.3)
    T.isnil(number(b), "and it goes")
    pass(1)
    T.truthy(idle(b), "nothing runs after")
    change("UPDATE_EXHAUSTION", { rested = 500 })
    T.isnil(number(b), "rest is no gain")
end)

T.test("xp feedback: Daylight UI's switch and its motion switch both stop the effects", function()
    local DUI, ns, b = load()
    T.truthy(ns.Daylight.SetSetting("InfoPanel", "xpGain", false), "the row takes a change while PenUltimate UI stands in")
    change("PLAYER_XP_UPDATE", { xp = 700 })
    T.isnil(number(b), "off: no number")
    T.isnil(piece(b, "under", "flash"), "no flash")
    T.truthy(ns.Daylight.SetSetting("InfoPanel", "xpGain", true))
    change("PLAYER_XP_UPDATE", { xp = 710 })
    T.eq(number(b), "+10", "on again")
    DUI:Set("general", "motion", false)
    T.isnil(number(b), "motion off ends one that runs")
    change("PLAYER_XP_UPDATE", { xp = 800 })
    T.isnil(number(b), "and starts none")
    T.eq(b.motion.shown.e, 800, "the value is set at once")
    T.truthy(idle(b))
end)

T.test("xp feedback: a level up runs a light as the old level fills; a gain meanwhile waits, and no value jumps back", function()
    local _, ns, b = load({ xp = 900 })
    change("PLAYER_LEVEL_UP", { xp = 50, max = 1200, level = 53 })
    T.truthy(b.motion.pending, "the old level fills")
    T.isnil(number(b), "a level up has no number, as in Daylight UI")
    local last, wrapped, lit = b.motion.shown.e, false, false
    local function watch(seconds)
        for _ = 1, math.floor(seconds * 60) do
            frame()
            local e = b.motion.shown.e
            if e < last then
                T.falsy(wrapped, "the fill falls once, as the level wraps")
                wrapped = true
            end
            last = e
            if piece(b, "under", "sweep") then lit = true end
        end
    end
    watch(0.2)
    change("PLAYER_XP_UPDATE", { xp = 170 })
    T.eq(number(b), "+120", "a gain meanwhile shows its number")
    T.isnil(piece(b, "under", "flash"), "its flash waits for the new level")
    watch(0.35)
    T.truthy(wrapped and lit, "wrapped, under the light")
    T.truthy(piece(b, "under", "flash"), "then it flashes")
    watch(2)
    T.eq(last, 170, "lands on the game's value")
    T.truthy(idle(b))
end)

T.test("xp feedback: a reputation gain turns the bar to the faction for Daylight UI's hold", function()
    local DUI, ns, b = load()
    watched(1000)
    stub.FireEvent("UPDATE_FACTION")
    T.eq(b.fx.turned, 0, "the first look only remembers")
    watched(1200)
    change("UPDATE_FACTION")
    T.truthy(piece(b, "top", "sweep"), "a light runs over it")
    pass(0.3)
    T.eq(b.fx.turned, 1, "the bar turned")
    T.eq(b.fx.repFace.left:GetText(), "Stormwind")
    T.eq(b.fx.repFace.center:GetText(), "20%")
    T.eq(b.view.layer:GetAlpha(), 0, "the experience is out of sight")
    pass(1)
    T.truthy(idle(b), "nothing runs while it holds")
    pass(2.8)
    stub.RunTimers()
    pass(0.5)
    T.eq(b.fx.turned, 0, "back to experience")
    T.eq(b.view.layer:GetAlpha(), 1)
    T.truthy(idle(b))
    watched(1100)
    change("UPDATE_FACTION")
    T.eq(b.fx.turned, 0, "a loss turns nothing")
    watched(2000, 5, "Ironforge")
    change("UPDATE_FACTION")
    T.eq(b.fx.turned, 0, "nor does another faction")
    DUI:Set("InfoPanel", "rep.enabled", true)
    watched(2500, 5, "Ironforge")
    change("UPDATE_FACTION")
    pass(0.3)
    T.eq(b.fx.turned, 0, "Daylight UI's own reputation bar shows it instead, once")
end)

T.test("xp feedback: with motion off the bar still turns, at once and with no light", function()
    local DUI, _, b = load()
    watched(1000)
    stub.FireEvent("UPDATE_FACTION")
    DUI:Set("general", "motion", false)
    watched(1200)
    change("UPDATE_FACTION")
    T.eq(b.fx.turned, 1)
    T.isnil(piece(b, "top", "sweep"))
    T.truthy(idle(b))
end)

T.test("xp feedback: at the level cap a reputation gain shows +N on the bar itself", function()
    game({ level = 60 })
    watched(1000)
    local _, ns = stub.LoadPlugin({ module = true, infopanel = true })
    ns.XPBar.DEFAULTS.look = "current"
    ns.XPBar.Layout()
    local b = ns.XPBar.Bar()
    watched(1500)
    change("UPDATE_FACTION")
    T.eq(number(b), "+500")
    T.truthy(piece(b, "under", "flash"))
    T.eq(b.fx.turned, 0, "nothing to turn to")
end)

T.test("xp feedback: the tooltip reads as Daylight UI's own does, for experience, a faction and the cap", function()
    local function both(ns, b, what)
        local XP = stub.infopanel.XP
        XP.CountBanked()
        local theirs = read(function() XP.frame:GetScript("OnEnter")(b.frame) end)
        XP.frame:GetScript("OnLeave")(b.frame)
        local ours = read(function() b.frame:GetScript("OnEnter")(b.frame) end)
        T.truthy(#theirs > 20, what .. ": Daylight UI's has lines")
        T.eq(ours, theirs, what)
        b.frame:GetScript("OnLeave")(b.frame)
        return ours
    end
    local _, ns, b = load()
    T.truthy(both(ns, b, "experience"):find("2 quests to turn in | 150", 1, true), "the quests ready")
    watched(1200)
    local text = both(ns, b, "with a faction")
    T.truthy(text:find("Stormwind", 1, true) and text:find("Standing", 1, true))
    pass(0.6)
    T.eq(b.fx.turned, 0, "the bar turns back as the pointer leaves")
    world.level = 60
    ns.XPBar.Draw()
    both(ns, b, "at the cap")
end)

T.test("xp feedback: the pointer turns the bar to the faction, clicks pass through, and the side is Daylight UI's row", function()
    local _, ns, b = load()
    watched(1200)
    T.truthy(b.frame:IsMouseMotionEnabled() and not b.frame:IsMouseClickEnabled())
    T.truthy(ns.Daylight.SetSetting("InfoPanel", "xp.tipSide", "right"), "the row takes a change while PenUltimate UI stands in")
    b.frame:GetScript("OnEnter")(b.frame)
    T.eq((GameTooltip:GetPoint(1)), "TOPLEFT", "opens at its right")
    pass(0.4)
    T.eq(b.fx.turned, 1)
    stub.FireEvent("UPDATE_FACTION")
    watched(1300)
    change("UPDATE_FACTION")
    pass(6)
    stub.RunTimers()
    pass(1)
    T.eq(b.fx.turned, 1, "stays past a gain's hold while the pointer does")
    b.frame:GetScript("OnLeave")(b.frame)
    pass(0.6)
    T.eq(b.fx.turned, 0)
    T.falsy(GameTooltip:IsShown() and GameTooltip:GetOwner() == b.frame, "the tooltip goes")
end)

T.test("xp feedback: a secret faction, or the bar switched off, shows and keeps nothing", function()
    local _, ns, b = load()
    watched(1000)
    stub.FireEvent("UPDATE_FACTION")
    faction.name = stub.Secret and stub.Secret("Stormwind") or faction.name
    faction.currentReactionThreshold = "x"
    change("UPDATE_FACTION")
    T.eq(b.fx.turned, 0)
    watched(1200)
    stub.FireEvent("UPDATE_FACTION")
    watched(1300)
    change("UPDATE_FACTION")
    change("PLAYER_XP_UPDATE", { xp = 700 })
    ns.mod.db.xp.enabled = false
    ns.XPBar.Apply()
    T.eq(b.fx.turned, 0)
    T.falsy(b.fx.driver:IsShown())
    T.isnil(number(b))
end)

T.test("xp feedback: colors, opacity and size are the player's, on a tiny bar and on Material C", function()
    local _, ns, b = load()
    for _, look in ipairs({ "current", "classic" }) do
        ns.XPBar.Set("look", look)
        for k, v in pairs({ h = 4, w = 1200, gainColor = "custom", gainCustom = { 1, 0, 0 }, gainAlpha = 0.5, gainSize = 20,
            flashColor = "custom", flashCustom = { 0, 1, 0 }, flashAlpha = 0.4, flashSize = 0.5 }) do
            T.truthy(ns.XPBar.Set(k, v), k)
        end
        change("PLAYER_XP_UPDATE", { xp = world.xp + 50 })
        T.eq(number(b), "+50", look)
        local r, g = b.fx.text:GetTextColor()
        T.eq(r .. " " .. g, "1 0", "the number's color")
        T.truthy(b.fx.text:GetAlpha() <= 0.5 and b.fx.text:GetAlpha() > 0.4, "its opacity")
        local t = piece(b, "under", "flash")
        T.eq(select(2, t:GetVertexColor()), 1, "the flash's color")
        T.near(select(2, across(b, "under", t)), 2, 0.01, "half the bar's height")
        T.truthy(t:GetAlpha() <= 0.4, "its opacity")
        pass(3)
    end
    ns.XPBar.Set("repColor", "custom")
    ns.XPBar.Set("repCustom", { 1, 0, 1 })
    T.eq(ns.Style.BytesHex(ns.XPBar.Colors({ rep = true, rested = 0, color = { 0, 1, 0 } }).earned), "#FF00FF", "the faction's color")
end)

T.test("xp feedback: the preview plays each one, touches nothing live and returns to its fixture", function()
    local _, ns, b = load()
    ns.Workspace.Open("xp")
    T.truthy(ns.Workspace.SelectTab(4), "the Gains section")
    stub.RunTimers()
    frame()
    local p = ns.WorkspaceXP.InFront()
    local rest = p.center:GetText()
    local function posed(why)
        T.truthy(number(p) == "+700" and piece(p, "under", "flash") and piece(p, "under", "sweep"), why)
        T.falsy(p.fx.driver:IsShown(), why .. ", still")
    end
    posed("the three pieces stand in the preview")
    ns.XPBar.Set("flashAlpha", 0.3)
    ns.Workspace.Refresh()
    T.near(piece(p, "under", "flash"):GetAlpha(), 0.3, 1e-6, "at the opacity set")

    -- The Reputation section's preview, made ahead of its page, is drawn last.

    local ahead = CreateFrame("Frame", nil, UIParent)
    ahead:SetSize(400, 100)
    ns.WorkspaceXP.DrawSpecimen(ahead, 400, 100, 1)
    ns.WorkspaceXP.Play("gain")
    pass(0.1)
    T.eq(number(p), "+700")
    T.truthy(piece(p, "under", "flash"))
    ns.WorkspaceXP.Play("level")
    local lit
    for _ = 1, 40 do
        frame()
        lit = lit or piece(p, "under", "sweep") ~= nil
    end
    T.truthy(lit, "the light")
    pass(2)
    T.eq(p.left:GetText(), "Level 47")
    stub.RunTimers()
    T.eq(p.center:GetText(), rest, "the fixture again")
    posed("standing again")
    ns.WorkspaceXP.Play("rep")
    pass(0.4)
    T.eq(p.fx.turned, 1)
    T.isnil(number(p), "alone")
    pass(4)
    stub.RunTimers()
    pass(1)
    ns.Workspace.Refresh()
    posed("standing again after it")
    T.truthy(read(function() ns.WorkspaceXP.Play("tip") end):find("2 quests to turn in", 1, true), "the tooltip")
    T.isnil(number(b), "the live bar shows none of it")
    T.eq(b.fx.turned, 0)
    ns.Workspace.Close()
end)
