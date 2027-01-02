local stub = require("stub")

-- A player whose class the client hides (docs/tasks/lane-look-hidden.yaml): UnitClass, UnitClassBase and any UnitIsUnit on
-- that unit answer secrets, as in a raid or a battleground.

local W = {}

-- The game's own class colors (RAID_CLASS_COLORS), which the pinned fake game holds for three classes.
W.COLORS = {
    WARRIOR = { 0.78, 0.61, 0.43 }, PALADIN = { 0.96, 0.55, 0.73 }, HUNTER = { 0.67, 0.83, 0.45 }, ROGUE = { 1, 0.96, 0.41 },
    PRIEST = { 1, 1, 1 }, SHAMAN = { 0, 0.44, 0.87 }, MAGE = { 0.25, 0.78, 0.92 }, WARLOCK = { 0.53, 0.53, 0.93 },
    DRUID = { 1, 0.49, 0.04 }, DEATHKNIGHT = { 0.77, 0.12, 0.23 },
}

local function undo(fn)
    stub.onReset = stub.onReset or {}
    table.insert(stub.onReset, fn)
end

local NAMES = { "UnitClass", "UnitClassBase", "UnitIsUnit" }
local real, hidden = {}, {}
for _, name in ipairs(NAMES) do real[name] = _G[name] end

-- Hides the class of each unit named (none: every class is plain again), until the fake game resets.
function W.Hide(...)
    hidden = {}
    for i = 1, select("#", ...) do hidden[select(i, ...)] = true end
    for _, name in ipairs(NAMES) do
        _G[name] = function(u, v, ...)
            local r = { real[name](u, v, ...) }
            if hidden[u] or name == "UnitIsUnit" and hidden[v] then
                for i = 1, math.max(#r, 1) do r[i] = stub.Secret(r[i]) end
            end
            return unpack(r, 1, math.max(#r, 1))
        end
    end
    undo(function()
        for name, fn in pairs(real) do _G[name] = fn end
    end)
end

function W.Colors()
    local was = {}
    for token, c in pairs(W.COLORS) do
        was[token] = RAID_CLASS_COLORS[token] or false
        RAID_CLASS_COLORS[token] = { r = c[1], g = c[2], b = c[3] }
    end
    undo(function()
        for token, c in pairs(was) do RAID_CLASS_COLORS[token] = c or nil end
    end)
end

-- The color a texture or a text was last given, secret or not.
function W.Ink(r)
    local c = r.__vertex
    if r.__textColor then c = r.__textColor end
    return { stub.Plain(c[1]), stub.Plain(c[2]), stub.Plain(c[3]) }
end

-- The color a line shows: its own, or the cell of the class lines (Media.CLASS_LINES) its secret class id picks, read from the file.
function W.Line(ns, t)
    local P = ns.Media.CLASS_LINES
    if t.__texture ~= P.file then return W.Ink(t) end
    local path = P.file:gsub("\\", "/"):match("PenUltimateUI/(Media/.*)$")
    local fh = assert(io.open((rawget(_G, "PU_ROOT") or "") .. path, "rb"))
    local s = fh:read("*a")
    fh:close()
    local i, side = stub.Plain(t.__cell) - 1, P.rows * P.cell
    local x, y = (i % P.rows) * P.cell + 8, math.floor(i / P.rows) * P.cell + 8
    local at = 18 + ((side - 1 - y) * side + x) * 4
    local b, g, r, a = s:byte(at + 1, at + 4)
    assert(a == 255, "an empty cell")
    T.deq({ unpack(t.__sheet) }, { P.rows, P.rows, P.cell, P.cell }, "its cells")
    local v = t.__vertex
    return { r / 255 * v[1], g / 255 * v[2], b / 255 * v[3] }
end

-- The classes whose layer over fill piece key of material m shows in the client: shown, and its sheet's filled cell drawn.
function W.Classes(ns, m, key)
    local set = m.classes and m.classes[key]
    local _, ids = ns.Daylight.ClassCells()
    local out = {}
    for token, t in pairs(set and set.layers or {}) do
        if t:IsShown() and stub.Plain(t.__cell) == ids[token] then out[#out + 1] = token end
    end
    return out, set
end

return W
