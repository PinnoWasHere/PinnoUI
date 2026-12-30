local stub = require("stub")
local R = require("reach")
local NW = require("npcworld")
require("former_look").Use()

-- The Chromatic window on Daylight UI's NPC window (Study 043-D B), its immersive scene, and the
-- Character window's per-window switch (docs/tasks/p3-window-reach.yaml).

local function frame(n)
    for _ = 1, n or 1 do
        stub.RunTimers()
        DaylightUI.Win.Followers.Tick()
        local d = DaylightUI.Win.Feel.Driver()
        if d then stub.RunOnUpdate(d, 1 / 30) end
        local m = DaylightUI.Motion.Driver()
        if m then stub.RunOnUpdate(m, 1 / 30) end
    end
end

local function loadNpc(version)
    return R.load(NW.world({}), { version = version })
end

local function turnIn()
    NW.Quest("COMPLETE", NW.Candles())
    frame(30)
    return DaylightUINpc
end

T.test("windows reach: every new window has a switch, on by default", function()
    local _, ns = loadNpc()
    local d = ns.DEFAULTS.windows
    for _, w in ipairs(ns.Style.WINDOW.windows) do T.eq(d[w[1] .. "On"], true, w[1]) end
    T.eq(d.enabled, true, "the windows are on for a new player")
    R.near(d.bodyColor, ns.Style.Hex("161819"), "body #161819")
    T.eq(d.borderSource, "class")
    for name, id in pairs(ns.Style.WINDOW.hosts) do
        local listed = false
        for _, w in ipairs(ns.Style.WINDOW.windows) do listed = listed or w[1] == id end
        T.truthy(listed, name .. " has a switch")
    end
end)

T.test("windows reach: the NPC window wears 043-D B, gives itself back alone, and goes back on a lost version", function()
    local DUI, ns = loadNpc()
    R.round(DUI, ns, "npc", turnIn, R.NPC, function() return DaylightUICharacter end, function() frame(30) end)
end)

T.test("windows reach: the NPC window keeps its function: a reward pick and the turn-in are Daylight UI's", function()
    local DUI, ns = loadNpc()
    R.set(ns, "enabled", true)
    local f = turnIn()
    R.dressedAs(DUI, ns, f, R.NPC, "npc")
    local N = stub.npc.Window
    T.eq(N.state.mode, "reward")
    T.eq(f.pages.talk.foot:Press(1), false, "no reward picked yet, as Daylight UI has it")
    T.eq(N.OnKey("2"), true)
    T.eq(N.state.choice, 2)
    T.eq(N.OnKey("SPACE"), true)
    T.deq(NW.Calls("GetQuestReward"), { { 2 } }, "the turn-in sent the picked reward")
    R.noErrors()

    -- Every button and row on the window takes clicks as Daylight UI made it: PinnoUI's body is
    -- under the content and takes none.

    local b = ns.Windows.Body(f)
    T.falsy(b:IsMouseEnabled())
    R.under(b, f, f:GetName())
end)

T.test("windows reach: a setting of the shared look reaches the NPC window and the Character window alike (D18)", function()
    local DUI, ns = loadNpc()
    R.set(ns, "enabled", true)
    local f = turnIn()
    R.set(ns, "bodyAlpha", 0.1)
    R.set(ns, "ruleAlpha", 0.9)
    R.dressedAs(DUI, ns, f, { body = 0.1, rule = 0.9, shadow = 0.26, shadowSize = 16 }, "npc")
    T.near(R.dressedOnShow(DUI, ns, DaylightUICharacter, "character"), 0.1, 1e-6, "the shared look moved")
    R.set(ns, "bodyAlpha", 0)
    R.set(ns, "ruleAlpha", 0)
    R.set(ns, "shadowAlpha", 0)
    R.set(ns, "borderAlpha", 0)
    local b = ns.Windows.Body(f)
    T.near(R.vc(b.housing.well)[4], 0, 1e-6, "background 0")
    T.near(R.vc(f.rule)[4], 0, 1e-6, "rule 0")
    T.falsy(b.shade.top:IsShown(), "no shadow at 0")
    R.set(ns, "borderSource", "custom")
    R.set(ns, "borderAlpha", 1)
    R.set(ns, "borderColor", { 1, 0, 0 })
    R.set(ns, "ruleAlpha", 0.5)
    R.set(ns, "ruleSource", "custom")
    R.set(ns, "ruleColor", { 0, 1, 0 })
    R.near(R.vc(f.rule), { 0, 1, 0 }, "a custom rule color")
    DaylightUICharacter:Show()
    R.near(R.vc(DaylightUICharacter.rule), { 0, 1, 0 }, "on the Character window too")
    DaylightUICharacter:Hide()
    R.noErrors()
end)

T.test("windows reach: the immersive scene takes the NPC look and its switch", function()
    local DUI, ns = loadNpc()
    local sc = DaylightUINpcScene
    T.truthy(sc, "fixture: the scene is built")
    sc:Show()
    local before = R.snapOf(ns, sc)
    R.set(ns, "enabled", true)
    R.dressedAs(DUI, ns, sc, R.NPC, "scene")
    R.set(ns, "npcOn", false)
    R.native(DUI, ns, sc, "scene off")
    R.sameSnap(before, R.snapOf(ns, sc), "scene off")
    R.noErrors()
end)

T.test("windows reach: the Character switch off gives the Character window back and ends its hooks", function()
    local CW = require("charworld")
    local world = CW.world({ items = { Head = CW.item("Crown", { quality = 3 }) } })
    local DUI, ns = R.load(world)
    local C = DUI.Char
    ToggleCharacter(DUI.IS_RETAIL and "ReputationFrame" or "SkillsFrame")
    C.Follow.Tick()
    stub.RunTimers()
    local f = C.window
    local before = R.snapOf(ns, f)
    R.set(ns, "enabled", true)
    T.truthy(next(ns.Windows.Hooks()), "fixture: hooks on")
    R.set(ns, "characterOn", false)
    T.isnil(next(ns.Windows.Hooks()), "the hooks ended")
    R.native(DUI, ns, f, "character off")
    R.sameSnap(before, R.snapOf(ns, f), "character off")
    T.eq(ns.Windows.Pending(), 0)
    R.dressedOnShow(DUI, ns, DaylightUINpc, "the NPC window stays dressed")
    R.set(ns, "characterOn", true)
    T.truthy(next(ns.Windows.Hooks()), "hooks back")
    R.dressedAs(DUI, ns, f, { body = 0.75, rule = 0, shadow = 0.26, shadowSize = 16 }, "character on again") -- its strip has a dividing line
    R.noErrors()
end)

-- Daylight UI holds a setting's callback in a fight until it ends (Core.lua 1050-1052), so a
-- switch flipped in a fight takes effect at the fight's end.
T.test("windows reach: in a fight a window's switch waits for the fight's end, and no error", function()
    local DUI, ns = loadNpc()
    R.set(ns, "enabled", true)
    local f = turnIn()
    stub.secure = true
    stub.EnterCombat()
    R.set(ns, "npcOn", false)
    R.dressedAs(DUI, ns, f, R.NPC, "npc still dressed in the fight")
    T.eq(stub.lockErrors or 0, 0, "nothing protected touched")
    stub.LeaveCombat()
    stub.RunTimers()
    R.native(DUI, ns, f, "npc given back at the fight's end")
    stub.EnterCombat()
    R.set(ns, "npcOn", true)
    R.native(DUI, ns, f, "npc still Daylight UI's in the fight")
    stub.LeaveCombat()
    stub.RunTimers()
    stub.secure = false
    R.dressedAs(DUI, ns, f, R.NPC, "npc after the fight")
    R.noErrors()
end)

local function labelsOf(ns)
    local labels = {}
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            local label = c and (c.o.label or c.text and c.text:GetText())
            if label then labels[type(label) == "function" and label() or label] = true end
        end
    end
    return labels
end

T.test("windows reach: the page has each window's switch and the quest tracker's own rows; opening it writes nothing", function()
    local _, ns = loadNpc()
    local stored = {}
    for k, v in pairs(ns.mod.db.windows) do stored[k] = v end
    ns.Workspace.Open("windows")
    local general = labelsOf(ns)
    for _, w in ipairs(ns.Style.WINDOW.windows) do T.truthy(general[w[2]], w[2] .. " switch") end
    local win = ns.Workspace.Window()
    local tab = T.sections(win)[2]
    T.truthy(tab, "a quest tracker tab")
    tab:GetScript("OnClick")(tab)
    local own = labelsOf(ns)
    for _, l in ipairs(ns.Style.WINDOW.tracker) do
        T.truthy(own[l[2] .. (l[7] and " (%)" or " opacity (%)")], l[2] .. " opacity")
        if l[5] then T.truthy(own[l[2] .. " size (px)"], l[2] .. " size") end
    end
    for k, v in pairs(stored) do T.eq(ns.mod.db.windows[k], v, "unchanged: " .. k) end
    R.noErrors()
end)

T.test("windows reach: a shell waiting for a fight's end, then its window switched off, stays Daylight UI's", function()
    local DUI, ns = loadNpc()
    local f = turnIn()
    local shell = R.shell(DUI, f)
    rawset(shell, "__protected", true)
    stub.secure = true
    stub.EnterCombat()
    R.set(ns, "enabled", true)
    T.eq(shell:IsShown(), true, "fixture: the shell waits in the fight")
    R.set(ns, "npcOn", false)
    stub.LeaveCombat()
    stub.RunTimers()
    stub.secure = false
    T.eq(shell:IsShown(), true, "the shell stays shown")
    shell:Hide()
    shell:Show()
    T.eq(shell:IsShown(), true, "and Daylight UI's own show is not undone")
    T.truthy(ns.Windows.Body(f) == nil or not ns.Windows.Body(f):IsShown(), "no PinnoUI body")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)
