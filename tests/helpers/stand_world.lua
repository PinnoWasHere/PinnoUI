-- Frames that know where they stand on the screen, which the fake client leaves out, and every value a frame was last
-- given. For the tests that a frame left as it is would have been laid out the same.
local stub = require("stub")
local L = require("live_aura_world")

local M = {}

local function share(point, low, high) return point:find(low) and 0 or point:find(high) and 1 or 0.5 end

-- The frame's left, bottom, width and height in its own units, from its first point.
local function rect(f, depth)
    if f == UIParent then return 0, 0, 1600, 900 end
    if depth > 20 or f:GetNumPoints() == 0 then return nil end
    local point, to, toPoint, x, y = f:GetPoint(1)
    to, toPoint = to or f:GetParent() or UIParent, toPoint or point
    local l, b, w, h = rect(to, depth + 1)
    if not l then return nil end
    local k, fw, fh = to:GetEffectiveScale() / f:GetEffectiveScale(), f:GetWidth() or 0, f:GetHeight() or 0
    return (l + w * share(toPoint, "LEFT", "RIGHT")) * k + (x or 0) - fw * share(point, "LEFT", "RIGHT"),
        (b + h * share(toPoint, "BOTTOM", "TOP")) * k + (y or 0) - fh * share(point, "BOTTOM", "TOP"), fw, fh
end

-- Gives every frame its GetRect for the rest of the run. The client works it out itself, so a count of Lua instructions
-- leaves it out.
function M.Places()
    stub.Widget.GetRect = function(f)
        local hook, mask, every = debug.gethook()
        debug.sethook()
        local l, b, w, h = rect(f, 0)
        if hook then debug.sethook(hook, mask, every) end
        return l, b, w, h
    end
end

local function text(v, depth)
    v = stub.Plain(v)
    if type(v) == "number" then return ("%.4f"):format(v) end
    if type(v) ~= "table" or getmetatable(v) or depth > 2 then return type(v) == "function" and "function" or tostring(v) end
    local out = {}
    for k, x in pairs(v) do out[#out + 1] = tostring(k) .. "=" .. text(x, depth + 1) end
    table.sort(out)
    return "{" .. table.concat(out, ",") .. "}"
end

-- Runs fn(given, sized) in such a client. given[object][setter] is what it was last handed, sized[object] how often its size was set.
function M.Run(fn)
    local W, was, given, sized = stub.Widget, {}, setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
    for name, set in pairs(W) do
        if type(name) == "string" and type(set) == "function" and name:find("^Set") and name ~= "SetScript" then
            was[name] = set
            W[name] = function(o, ...)
                local args = {}
                for i = 1, select("#", ...) do args[i] = text((select(i, ...)), 0) end
                local mine = given[o] or {}
                given[o] = mine
                if name == "SetSize" then sized[o] = (sized[o] or 0) + 1 end
                mine[(name == "SetPoint" or name == "SetAttribute") and name .. " " .. tostring(args[1]) or name] = table.concat(args, " ")
                return set(o, ...)
            end
        end
    end
    was.GetRect, W.GetRect = W.GetRect, function(f) return rect(f, 0) end
    local ok, err = pcall(fn, given, sized)
    for name, f in pairs(was) do W[name] = f end
    if not ok then error(err, 0) end
end

-- kind's world (live_aura_world), with the frames looked at (roots), its mover (key) and layout() for all of them.
function M.World(kind, look)
    local DUI, ns = L.world(kind, look, {})
    local group = kind == "raid" and ns.Raid or kind == "party" and ns.Party or nil
    local at = { DUI = DUI, ns = ns, roots = {}, key = group and (kind == "raid" and group.Mover(group.LiveSize()) or "party") }
    if group then
        at.layout = function() group.Apply() L.settle() end
        for i = 1, 5 do at.roots[group.Tile(i).Frame().frame] = true end
    else
        local one = kind == "target" and ns.Player.Target or ns.Player
        at.key, at.layout = one.key or ns.Player.KEY, function() one.Layout() L.settle() end
        at.roots[one.Frame().frame] = true
        if one.Frame().powerHolder then at.roots[one.Frame().powerHolder] = true end
    end
    return at
end

-- What at's frames and all in them were last given.
function M.Shot(at, given)
    local out = {}
    for o, values in pairs(given) do
        local f = o
        for _ = 1, 30 do
            if at.roots[f] then
                out[o] = {}
                for k, v in pairs(values) do out[o][k] = v end
                break
            end
            f = type(f) == "table" and f.GetParent and f:GetParent()
            if not f then break end
        end
    end
    return out
end

-- How many values differ from shot a to shot b, and the first in words.
function M.Differ(a, b)
    local n, first = 0, ""
    for o, values in pairs(b) do
        for k, v in pairs(values) do
            local old = a[o] and a[o][k]
            if old ~= v then
                n = n + 1
                if n == 1 then first = ("%s %s: %s, then %s"):format(o:GetObjectType(), k, tostring(old), v) end
            end
        end
    end
    return n, first
end

-- How often at's frames were laid out: each layout sets their size, and a mover's own placing never does.
function M.Laid(at, sized)
    local n = 0
    for f in pairs(at.roots) do n = n + (sized[f] or 0) end
    return n
end

M.settle = L.settle
return M
