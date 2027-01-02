local stub = require("stub")
local H = require("pu_harness")

-- Watches what PenUltimate UI does to the bags' slots in a fight (docs/tasks/p3-parts-bags.yaml). A slot is an
-- item button or a bag of the strip, and its pieces are every region and frame under it, at any depth,
-- whenever they were made. Each call whose stack holds PenUltimate UI's code counts, through any wrapper (a
-- hook, a painter of Daylight UI's, a timer), and is named with PenUltimate UI's line that led to it.
--
-- The methods are wrapped from before the world loads (Rec.Install), so a hook PenUltimate UI or Daylight UI
-- puts on one widget calls the wrapped method too. A method stored on a widget itself (the cooldown's
-- GetCountdownFontString) is wrapped as it is stored on a slot's piece, and as a slot is made or a
-- recording starts.

local Rec = {}

local ALLOWED = { SetVertexColor = true, SetAlpha = true, Show = true, Hide = true }
local WEAK = { __mode = "k" }

local slots, own = setmetatable({}, WEAK), setmetatable({}, WEAK)
local list                                          -- the calls while a recording runs
local undo, sweep

-- The slot t hangs from or is, or nil.
local function slotOf(t)
    while type(t) == "table" do
        if slots[t] then return t end
        local p = rawget(t, "__parent")
        local strip = type(p) == "table" and rawget(p, "slots")
        if type(strip) == "table" and not rawget(p, "set") then
            for _, b in ipairs(strip) do if b == t then return t end end
        end
        t = p
    end
end

-- PenUltimate UI's lines on the stack, the innermost first (nil: none), and whether no other addon's code
-- lies inside the first.
local LINES = 5

local function ours()
    local direct, out = true, nil
    for level = 3, 80 do
        local at = debug.getinfo(level, "Sl")
        if not at then break end
        if H.IsPluginFile(at.source) then
            out = out or {}
            out[#out + 1] = at.source:match("%w+%.lua$") .. ":" .. at.currentline
            if #out == LINES then break end
        elseif not out and at.what ~= "C" and not at.source:find("tests/") then
            direct = false
        end
    end
    return out and table.concat(out, " < "), direct
end

-- The game says it is a fight and its lockdown is on. PLAYER_REGEN_DISABLED runs just before that.
local function phase()
    if not stub.combat then return "peace" end
    return stub.enteringCombat and "entering" or "fight"
end

local function note(t, name)
    if not list or not slotOf(t) then return end
    local at, direct = ours()
    if not at then return end
    local what = own[t] and "own" or slots[t] and "slot" or "piece"
    list[#list + 1] = { what = what, name = name, at = at, through = not direct, phase = phase() }
end

function Rec.Install()
    if undo then return end
    local mt = getmetatable(UIParent)
    local index, newindex = mt.__index, mt.__newindex
    local wrapped = {}
    local wrappers = setmetatable({}, WEAK)
    local function wrap(k, m)
        if wrappers[m] then return m end
        local byM = wrapped[k]
        if not byM then byM = setmetatable({}, WEAK) wrapped[k] = byM end
        local w = byM[m]
        if not w then
            w = function(self, ...)
                if list then note(self, k) end
                return m(self, ...)
            end
            if k == "CreateTexture" or k == "CreateFontString" or k == "CreateMaskTexture" then
                local call = w
                w = function(...)
                    local t = call(...)
                    local at, direct = ours()
                    if at and direct then own[t] = true end
                    return t
                end
            end
            byM[m], wrappers[w] = w, true
        end
        return w
    end
    mt.__index = function(t, k)
        local m = index(t, k)
        if type(m) == "function" and type(k) == "string" then return wrap(k, m) end
        return m
    end
    mt.__newindex = function(t, k, v)
        if type(k) == "string" and not k:find("^__") and not own[t] then
            if list then note(t, "field " .. k) end
            if type(v) == "function" and slotOf(t) then v = wrap(k, v) end
        end
        rawset(t, k, v)
    end

    -- Wraps the methods stored on t and on everything under it.

    sweep = function(t)
        for k, v in pairs(t) do
            if type(v) == "function" and not k:find("^__") then rawset(t, k, wrap(k, v)) end
        end
        for _, kid in ipairs(stub.Children(t, function() return true end, {})) do sweep(kid) end
    end

    local create, hook
    undo = function()
        mt.__index, mt.__newindex = index, newindex
        if create then _G.CreateFrame, _G.hooksecurefunc = create, hook end
        list, undo, sweep = nil, nil, nil
    end

    -- Runs once the world's own CreateFrame is there.

    Rec.World = function()
        create, hook = CreateFrame, hooksecurefunc
        _G.CreateFrame = function(kind, name, parent, template)
            if list then note(parent, "CreateFrame") end
            local f = create(kind, name, parent, template)
            if kind == "ItemButton" then
                slots[f] = true
                sweep(f)
            end
            return f
        end
        _G.hooksecurefunc = function(t, ...)
            if list and type(t) == "table" then note(t, "hooksecurefunc") end
            return hook(t, ...)
        end
    end
end

function Rec.Remove() if undo then undo() end end

function Rec.Start()
    for b in pairs(slots) do sweep(b) end
    for _, at in ipairs({ stub.bags.Slots, stub.bags.Bank }) do
        for _, b in ipairs(at.strip and at.strip.slots or {}) do sweep(b) end
    end
    list = {}
end

function Rec.Stop()
    local out = list or {}
    list = nil
    return out
end

-- The recorded calls PenUltimate UI may not make, as lines: in the lockdown, anything that is not a color, an
-- opacity or a shown state of its own texture. A read counts too, but for IsForbidden, which every region answers. The color of
-- words Daylight UI is painting is PenUltimate UI's to give (Daylight.HoldAccent).
function Rec.Bad(calls)
    local bad = {}
    for _, c in ipairs(calls) do
        local fine = c.what == "own" and ALLOWED[c.name] or c.name == "IsForbidden" or c.name == "SetTextColor" and c.through
        if c.phase == "fight" and not fine then
            local line = c.what .. ":" .. c.name .. " by " .. c.at .. (c.through and " through another's code" or "")
            if not bad[line] then
                bad[line] = true
                bad[#bad + 1] = line
            end
        end
    end
    return bad
end

return Rec
