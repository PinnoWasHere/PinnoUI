local stub = require("stub")
local W = require("target_world")
local S = require("secondary_world")
local G = require("party_world")
require("former_look").Use()

-- Who interrupted a cast, on PenUltimate UI's cast bars (docs/tasks/kicked-by.yaml).

local KICKER = "Player-1-0000KICK"
local NAMED = "Kicked by Valeera"
local function word() return rawget(_G, "INTERRUPTED") or "Interrupted" end

local function kicker(id)
    stub.units[id or "party1"] = { name = "Valeera", isPlayer = true, class = "MAGE", guid = KICKER }
end

local function target()
    local DUI, ns = W.load({ target = W.mob() })
    kicker()
    return DUI, ns, ns.Player.Target.cast
end

local function cast(unit, guid)
    stub.units[unit].cast = { name = "Shadow Bolt", spellID = 686, duration = stub.Duration(3) }
    stub.FireEvent("UNIT_SPELLCAST_START", unit, guid or "Cast-1", 686)
end

-- Runs cast bar c's reveal, then its turn from the spell's name to the word to its end.
local function settle(c)
    if c.revealer:GetScript("OnUpdate") then stub.RunOnUpdate(c.revealer, 1) end
    for _ = 1, 100 do
        if not c.turner:GetScript("OnUpdate") then return end
        stub.RunOnUpdate(c.turner, 0.01)
    end
    error("the turn never ends")
end

local function kick(c, unit, by, guid)
    stub.units[unit].cast = nil
    stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", unit, guid or "Cast-1", 686, by, nil)
    settle(c)
end

-- What cast bar c says, without its color escapes.
local function reads(c)
    return (tostring(stub.Text(c.bar.label)):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function clean() T.eq(table.concat(stub.errors, "\n"), "") end

T.test("kicked by: the Target's bar names who interrupted in their class color, on the interrupted look", function()
    local _, ns, c = target()
    cast("target")
    kick(c, "target", KICKER)
    T.truthy(c.state.holding and c.holder:IsShown(), "the bar holds")
    T.eq(stub.Text(c.bar.label), "Kicked by " .. ns.Style.TextCode(ns.Style.ClassTextColor("MAGE"), "Valeera"))
    T.truthy(c.bar.mat.accents.fault:IsShown(), "the fault line stays")
    clean()
end)

T.test("kicked by: a channel stopped by somebody names them too", function()
    local _, _, c = target()
    stub.units.target.channel = { name = "Hellfire", spellID = 1949, duration = stub.Duration(3) }
    stub.FireEvent("UNIT_SPELLCAST_CHANNEL_START", "target", "Cast-1", 1949)
    stub.units.target.channel = nil
    stub.FireEvent("UNIT_SPELLCAST_CHANNEL_STOP", "target", "Cast-1", 1949, KICKER, nil)
    settle(c)
    T.eq(reads(c), NAMED)
    clean()
end)

T.test("cast name: a channel the client names only Channeling shows its spell, and a name of its own stays", function()
    local _, _, c = target()
    _G.CHANNELING = "Channeling"
    local function channel(shown, real)
        stub.units.target.channel = { name = real or "Hellfire", displayName = shown, spellID = 1949, duration = stub.Duration(3) }
        stub.FireEvent("UNIT_SPELLCAST_CHANNEL_START", "target", "Cast-1", 1949)
        return stub.Text(c.bar.label)
    end
    T.eq(channel("Channeling"), "Hellfire", "the word alone")
    T.eq(channel("Raining fire"), "Raining fire", "a name of its own")
    T.eq(channel(stub.Secret("Channeling"), stub.Secret("Hellfire")), "Hellfire", "a secret one, in a fight")
    clean()
end)

T.test("kicked by: a secret interrupter's name goes to the text whole, in the text's own color", function()
    local _, _, c = target()
    cast("target")
    stub.EnterCombat()
    kick(c, "target", stub.Secret(KICKER))
    T.eq(c.bar.label.__plainText, NAMED, "no class color from a secret class")
    T.eq(type(c.bar.label.__text), "table", "the text is secret")
    stub.LeaveCombat()
    clean()
end)

T.test("kicked by: with nobody to name, or Daylight UI's setting off, the bar says Interrupted", function()
    local DUI, _, c = target()
    cast("target")
    kick(c, "target", KICKER)
    T.eq(reads(c), NAMED)
    cast("target", "Cast-2")
    kick(c, "target", nil, "Cast-2")
    T.eq(reads(c), word(), "no interrupter")
    cast("target", "Cast-3")
    kick(c, "target", "Creature-0-1-1-1-9-0000NOBODY", "Cast-3")
    T.eq(reads(c), word(), "one the game cannot name")
    DUI:Set("UnitFrames", "casts.kickedBy", false)
    cast("target", "Cast-4")
    kick(c, "target", KICKER, "Cast-4")
    T.eq(reads(c), word(), "the setting off")
    clean()
end)

T.test("kicked by: a Daylight UI without the lookup leaves the bar saying Interrupted", function()
    local DUI, _, c = target()
    local lookup = DUI.Motion.KickerName
    DUI.Motion.KickerName = nil
    cast("target")
    kick(c, "target", KICKER)
    T.eq(reads(c), word())
    DUI.Motion.KickerName = lookup
    cast("target", "Cast-2")
    kick(c, "target", KICKER, "Cast-2")
    T.eq(reads(c), NAMED)
    clean()
end)

T.test("kicked by: the name holds as long as Daylight UI's, and a new cast takes the bar over", function()
    local DUI, ns, c = target()
    local after, asked = _G.C_Timer.After, {}
    _G.C_Timer.After = function(s, f)
        if debug.traceback("", 2):find("PlayerTiming") then asked[#asked + 1] = s end
        return after(s, f)
    end
    cast("target")
    kick(c, "target", KICKER)
    local named = asked[#asked]
    cast("target", "Cast-2")
    T.eq(reads(c), "Shadow Bolt", "the next cast")
    kick(c, "target", nil, "Cast-2")
    _G.C_Timer.After = after
    T.eq(named, DUI.Motion.KICKED_BY_FOR, "with a name")
    T.eq(asked[#asked], ns.Style.CAST.shatter.hold, "the word alone holds until the shatter is over")
    clean()
end)

T.test("kicked by: with Show interrupts off the name still shows, and nothing without one", function()
    local DUI, _, c = target()
    DUI:Set("UnitFrames", "casts.flash", false)
    cast("target")
    kick(c, "target", nil)
    T.falsy(c.state.holding, "no word")
    cast("target", "Cast-2")
    kick(c, "target", KICKER, "Cast-2")
    T.truthy(c.state.holding, "the name")
    T.eq(reads(c), NAMED)
    clean()
end)

T.test("kicked by: another target drops the name at once", function()
    local _, _, c = target()
    cast("target")
    kick(c, "target", KICKER)
    T.eq(reads(c), NAMED)
    W.retarget(W.mob({ name = "Idle Kobold", guid = "Creature-0-1-1-1-2-0000KOBOLD" }))
    T.eq(stub.Text(c.bar.label), "")
    T.falsy(c.state.holding)
    clean()
end)

T.test("kicked by: the Focus names them", function()
    local _, ns = S.load({ on = "focus", focus = S.mob() })
    kicker()
    cast("focus")
    local c = ns.Player.Focus.cast
    kick(c, "focus", KICKER)
    T.eq(reads(c), NAMED)
    clean()
end)

T.test("kicked by: a party member's bar names them", function()
    local _, ns = G.Load()
    kicker("party2")
    cast("party1")
    local c = ns.Party.Tile(1).cast
    kick(c, "party1", KICKER)
    T.eq(reads(c), NAMED)
    clean()
end)

T.test("kicked by: your own bar says Interrupted, as Daylight UI's", function()
    local _, ns = W.load({ target = W.mob() })
    ns.mod.db.player.enabled = true
    ns.Player.Production.Apply()
    kicker()
    cast("player")
    local c = ns.Player.Production.cast
    kick(c, "player", KICKER)
    T.eq(reads(c), word())
    clean()
end)

-- Opens page id's tab: a function giving the control with a label there, or nil.
local function open(ns, id, tab)
    ns.Workspace.Open(id)
    local win = ns.Workspace.Window()
    for i = 1, #T.sections(win) do
        ns.Workspace.SelectTab(i)
        if win.pageTab.id == tab then break end
    end
    T.eq(win.pageTab.id, tab, id)
    return function(label)
        for _, r in ipairs(win.page.rows) do
            for _, c in ipairs(r.controls or { r }) do
                if c and c.o and c.o.label == label then return c end
            end
        end
    end
end

T.test("kicked by: Show who interrupted is on the Target's and the Focus's cast pages, not on the Player's", function()
    local DUI, ns = W.load({ target = W.mob() })
    for id, want in pairs({ target = true, focus = true, player = false }) do
        local c = open(ns, id, "cast")("Show who interrupted")
        T.eq(c ~= nil, want, id)
        if c then
            c.o.set(false)
            T.eq(DUI.API.GetSetting("UnitFrames", "casts.kickedBy"), false, id .. " writes Daylight UI's setting")
            c.o.set(true)
        end
    end
    ns.Workspace.Close()
    clean()
end)

T.test("kicked by: Global appearance's interrupted bar shows a sample name while the setting is on", function()
    local DUI, ns = W.load({ target = W.mob() })
    open(ns, "general", "casts")
    local bar = ns.WorkspaceCastPreview.Bar("interrupted")
    T.eq(reads(bar), "Kicked by " .. ns.PlayerTiming.SAMPLE_KICKER.name)
    DUI:Set("UnitFrames", "casts.kickedBy", false)
    ns.Workspace.Layout()
    T.eq(reads(bar), word())
    ns.Workspace.Close()
    clean()
end)
