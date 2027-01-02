-- /puui unlock and /dui unlock (docs/tasks/lane-look-unlock.yaml, D33): each piece has one handle, on Daylight UI's real movers.
local stub = require("stub")
local W = require("unlock_world")
local MINE = W.MINE

-- Daylight UI's own movers PenUltimate UI does not replace: each keeps its handle in /dui unlock with every module of PenUltimate UI's on (the owner,
-- 2026-12-27). A mover Daylight UI adds must be put here or in PenUltimateUI/Settings/Unlock.lua.
local LEFT = {}
for keys in ([[
    unitframes.pettarget unitframes.raidPets unitframes.personal unitframes.leader unitframes.focusCastbar unitframes.healermana
    actionbars.main actionbars.bar2 actionbars.left actionbars.right actionbars.bar5 actionbars.bar6 actionbars.bar7 actionbars.bar8
    actionbars.stance actionbars.pet actionbars.possess actionbars.totembar actionbars.microMenu actionbars.bagBar
    buffs.reminders buffs.buff buffs.debuff tooltip procs.anchor qol.flight qol.bg welcome infopanel.rep
    game.LossOfControlFrame game.LootFrame game.GroupLootContainer game.AlertFrame
    game.UIErrorsFrame game.MirrorTimerContainer game.UIWidgetTopCenterContainerFrame game.UIWidgetBelowMinimapContainerFrame
    game.TicketStatusFrame game.ChatAlertFrame plugin.FieldKit.reminders
]]):gmatch("%S+") do LEFT[keys] = true end

-- Daylight UI's arena frames stay on retail (Carriers.STAYS).

-- Healer Mana starts on there, and PenUltimate UI's stands in for Daylight UI's.

if os.getenv("PENULTIMATEUI_GAME") == "retail" then
    LEFT["unitframes.arena"], LEFT["unitframes.healermana"] = true, nil
end

local function pui(words) SlashCmdList.PENULTIMATEUI(words) end
local function dui(words) SlashCmdList.DAYLIGHTUI(words) end

local function areas(DUI)
    local out = {}
    for _, a in ipairs(DUI.Movers.Areas()) do out[a.key] = true end
    return out
end

local function switchButton(DUI)
    for _, b in ipairs(DUI.Movers.BarButtons()) do
        local words = b.text:GetText()
        if words == "PenUltimate UI only" or words == "All frames" then return b end
    end
end

T.test("unlock: with every module on each piece has one handle: PenUltimate UI's in both, the rest in /dui unlock", function()
    local DUI, ns = W.Load()
    local M = DUI.Movers
    local frame = CreateFrame("Frame", nil, UIParent)
    T.truthy(DUI.API.For("FieldKit").RegisterMover(frame, "reminders", "Field Kit reminders", { "CENTER" }), "another plugin's mover")
    ns.Daylight.SetOwn("enabled", false)
    W.Run()
    dui("unlock")
    dui("lock")                                     -- the battleground timers are made in the first unlock
    dui("unlock")
    local before = W.Handles(DUI)                   -- what Daylight UI has alone
    dui("lock")
    ns.Daylight.SetOwn("enabled", true)
    W.Run()
    dui("unlock")
    local all = W.Handles(DUI)
    pui("unlock")
    local ours = W.Handles(DUI)
    local names = {}
    for _, key in ipairs(M.Keys()) do
        if LEFT[key] then
            T.eq(all[key], before[key], key .. " in /dui unlock, as with PenUltimate UI off")
            T.falsy(ours[key], key .. " in /puui unlock")
        else
            T.eq(all[key], ours[key], key .. " is PenUltimate UI's in both, or replaced and in neither")
        end
        if all[key] then
            local name = M.Get(key).label:lower()
            T.isnil(names[name], "two handles called " .. name)
            names[name] = key
        end
    end
    for _, key in ipairs({ "player", "target", "targettarget", "focus", "focustarget", "pet", "party", "raid10", "raid20", "raid40", LEFT["unitframes.arena"] and "player" or "arena", "xp",
        "meter.main" }) do
        T.truthy(ours[MINE .. key], key .. " has PenUltimate UI's handle")
        T.isnil(all["unitframes." .. key], key .. "'s other handle")
    end
    for _, key in ipairs({ "chat", "infopanel", "infopanel.databar", "infopanel.tracker", "qol.loot", "qol.zone", "qol.afk", "unitframes.pull", "combattext.heals",
        "combattext.notes" }) do
        T.truthy(ours[key], key .. " moves with /puui unlock")
    end
    for _, key in ipairs({ "unitframes.pettarget", "buffs.reminders", "game.AlertFrame", "actionbars.main",
        "plugin.FieldKit.reminders" }) do
        T.truthy(all[key], key .. " moves with /dui unlock")
    end
    W.Done(DUI)
end)

T.test("unlock: the bar's button, and either command typed in the other, change what shows without locking, with the box's areas", function()
    local DUI = W.Load()
    local M, locks = DUI.Movers, 0
    DUI.On("UnlockChanged", function(on) if not on then locks = locks + 1 end end)
    dui("unlock")
    T.truthy(W.Shown(DUI, MINE .. "player"), "PenUltimate UI's in /dui unlock")
    T.truthy(W.Shown(DUI, "welcome"))
    T.truthy(areas(DUI).chat)
    T.truthy(areas(DUI).combattext)
    local b = switchButton(DUI)
    T.eq(b.text:GetText(), "PenUltimate UI only")
    M.OpenEditor("welcome")
    b:GetScript("OnClick")(b)
    T.eq(b.text:GetText(), "All frames")
    T.truthy(W.Shown(DUI, MINE .. "player"))
    T.falsy(W.Shown(DUI, "welcome"))
    T.falsy(DUI.Motion.Shown(M.Editor()), "the hidden piece's editor closes")
    T.truthy(areas(DUI).chat)
    T.truthy(areas(DUI).combattext, "PenUltimate UI's messages")
    b:GetScript("OnClick")(b)
    T.truthy(W.Shown(DUI, "welcome"), "the button again")
    pui("unlock")
    T.falsy(W.Shown(DUI, "welcome"))
    T.eq(b.text:GetText(), "All frames")
    T.eq(locks, 0)
    dui("unlock")
    T.truthy(W.Shown(DUI, MINE .. "player"))
    T.truthy(W.Shown(DUI, "welcome"))
    pui("lock")
    T.falsy(M.unlocked)
    T.eq(locks, 1)
    pui("unlock")
    dui("lock")
    T.falsy(M.unlocked)
    W.Done(DUI)
end)

T.test("unlock: a drag in /puui unlock snaps to a piece whose handle is away, and not to one PenUltimate UI stands in for", function()
    local DUI = W.Load()
    local M = DUI.Movers
    pui("unlock")

    -- The fake game works out no center: each piece says its own.

    local at = { welcome = 700, ["unitframes.player"] = 900 }
    for key, x in pairs(at) do M.Get(key).frame.GetCenter = function() return x, x end end
    local h = M.Handle(MINE .. "player")
    h:GetScript("OnMouseDown")(h, "LeftButton")
    h:GetScript("OnDragStart")(h, "LeftButton")
    local function has(key)
        local f = M.Get(key).frame
        local x = at[key] * f:GetEffectiveScale() / UIParent:GetEffectiveScale()
        for _, r in ipairs(h.others) do
            if math.abs((r.l + r.r) / 2 - x) < 0.01 and math.abs((r.t + r.b) / 2 - x) < 0.01 then return true end
        end
        return false
    end
    T.truthy(has("welcome"), "the welcome line")
    T.falsy(has("unitframes.player"), "Daylight UI's player frame")
    h:GetScript("OnDragStop")(h, "LeftButton")
    W.Done(DUI)
end)
