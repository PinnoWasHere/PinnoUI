local stub = require("stub")
local W = require("secondary_world")
local TW = require("tot_world")
local P = require("parity")
local U = require("unit_parity")

-- The target of target's, focus's and pet's live frames after each pick on their pages, against a frame
-- built from the same settings (docs/tasks/bug-focus-power-page.yaml): a pick that draws late or in part
-- shows as a difference.

local M = {}

local function load(name)
    local _, ns
    if name == "targettarget" then
        _, ns = TW.load({ on = true, target = TW.mob({}), tot = TW.ally({}) })
    else
        _, ns = W.load({ on = name, focus = W.mob({}), pet = W.beast() })
    end
    U.client()
    ns.Workspace.StepAhead = function() return false end
    return ns, name == "targettarget" and ns.Player.TargetTarget or name == "focus" and ns.Player.Focus or ns.Player.Pet
end

local function side(I)
    local f = I.Frame()
    local s = { frames = { f.frame }, from = {}, skip = {}, unit = P.Screen(), alpha = { [f.frame] = 1 },
        names = { frame = f, cast = I.cast and I.cast.bar } }
    if I.cast and I.cast.holder then s.frames[2] = I.cast.holder end
    return s
end

-- What inst's frame draws unlike one built now from its settings.
local function late(ns, inst)
    local I = ns.Player.New({ key = inst.key .. ".fresh", unit = inst.unit, description = inst.description,
        store = function() return (inst.Settings()) end, events = false })
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetScale(inst.Frame().frame:GetScale())
    host:SetSize(1, 1)
    host:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    I.Start(host)
    local frame = I.Frame().frame
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
    I.Layout()
    local d = P.Diff(side(inst), side(I))
    host:Hide()
    return d
end

-- Picks every value of every control on name's page tabs (all when nil), comparing after each, before any
-- frame passes. A dropdown stays at its last choice, so the controls that rest on it are picked too.
function M.sweep(name, tabs)
    local ns, inst = load(name)
    inst.Set("showPower", true)
    inst.Set("showPowerText", true)
    if tabs and not tabs.Rail then inst.Set("rail.on", false) end     -- the Text tab's name stands in the body then
    local checks, found = 0, {}
    W.visit(ns, name, function(c, tab)
        local o = c.o
        if not (o.get and o.set) or tab == "header" or (tabs and not tabs[tab]) or U.off(c) then return end
        local default = o.reset and not o.choices
        for _, v in ipairs(U.values(c)) do
            o.set(v[1])
            checks = checks + 1
            for _, d in ipairs(late(ns, inst)) do
                found[#found + 1] = ("%s, %s = %s: %s %s"):format(tab, o.label, v[2], d.name, d.what)
            end
        end
        if default then o.reset.run() end
        if o.label == "Show power" or o.label == "Show power value" then o.set(true) end
    end)
    T.eq(table.concat(found, "\n", 1, math.min(#found, 10)), "")
    return checks
end

return M
