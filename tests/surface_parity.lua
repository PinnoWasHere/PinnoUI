local stub = require("stub")
local H = require("pu_harness")
local P = require("parity")
local U = require("unit_parity")

-- The surface pages (Enemy nameplates, Buffs, Action bars, Tooltips, Minimap) under the parity
-- comparer (parity.lua, D17). Each surface has a world of its own: the live surface in the fake game on its
-- preview's fixture, and the page open beside it. It gives diff(id), the differences now; opening
-- pages, sweeping controls and reporting are the unit pages' (unit_parity.lua).

local S = {}
local T = rawget(_G, "T")

local World = setmetatable({}, { __index = U.World })
World.__index = World
S.World = World

-- A world class of its own.
function S.class()
    local c = setmetatable({}, { __index = World })
    c.__index = c
    return c
end

-- Fits the fake game's frames to the client's; call it before the addon loads.
function S.before()
    stub.onReset = stub.onReset or {}
    U.client()
    stub.AlphaRule = true

    -- A bar's color is its fill's vertex color, which ends a gradient on it (Daylight UI's Style.SetBarGradient counts
    -- on that). The fake game notes the two apart.

    local W = stub.Widget
    local own, set = rawget(W, "SetStatusBarColor"), W.SetStatusBarColor
    function W:SetStatusBarColor(...)
        local fill = self:GetStatusBarTexture()
        if type(fill) == "table" then rawset(fill, "__gradient", nil) end
        return set(self, ...)
    end
    table.insert(stub.onReset, function()
        stub.AlphaRule = nil
        W.SetStatusBarColor = own
    end)
end

-- World o { ns, DUI, ... } of class c, its previews drawn as their pages open and fitted as in the client.
function S.new(c, o)
    o.stepAhead = o.ns.Workspace.StepAhead
    o.ns.Workspace.StepAhead = function() return false end
    U.measured(o.ns)
    o.found, o.count, o.missed = {}, 0, {}
    return setmetatable(o, c)
end

-- No surface queues an attack (unit_parity.lua W:queue).
function World:queue() end

-- Opens page id at tab.
function World:open(id, tab)
    local WS = self.ns.Workspace
    WS.Open(id)
    stub.RunTimers()
    if tab then
        for _, b in ipairs(T.sections(WS.Window())) do
            if b.text:GetText() == tab then b:GetScript("OnClick")(b) end
        end
        stub.RunTimers()
    end
    self.page = { id = id, tab = tab }
end

-- Opens Settings on page id and makes every other preview ahead of its page, as an open window does. Returns how
-- many steps that took.
function World:ahead(id)
    self:open(id)
    local n = 0
    while self.stepAhead() do
        stub.RunTimers()
        n = n + 1
        assert(n < 400, "parity: the previews never end")
    end
    return n
end

-- The window at scale k by its mover, as unlock mode sets it.
function World:windowAt(k)
    self.ns.Workspace.Window().p.frame:SetScale(k)
    self.ns.Workspace.Layout()
    stub.RunTimers()
end

-- Mover key's own scale k, as its handle's wheel sets it in unlock mode; it fails when the mover did not take it.
function World:pieceScale(key, k)
    self.DUI.Movers.SetPieceScale(key, k)
    stub.RunTimers()
    T.near(self.DUI.Movers.PieceScale(key), k, 1e-6, key .. " at a scale of its own")
end

-- Page id's tab open while Daylight UI's General scale goes to 80%, 130% and back. now(self): the live
-- surface's scale on the screen. o.fixed: General does not size this surface.
function World:generalScale(id, tab, now, o)
    o = o or {}
    self:open(id, tab)
    local was = now(self)
    for _, v in ipairs({ 0.8, 1.3, 1 }) do
        self.DUI:Set("general", "scale", v)
        stub.RunTimers()
        self:check(("General scale %d%%"):format(v * 100))
        T.near(now(self) / was, o.fixed and 1 or v, 1e-6, ("the live side at General scale %d%%"):format(v * 100))
    end
    self:clean(id .. " at General's scale")
end

-- Frames pass, so Daylight UI's fades and sweeps end.
function World:tick(n)
    for _ = 1, n or 1 do
        stub.RunTimers()
        for _, d in ipairs(H.OnUpdateFrames()) do
            if (d.ours or d.src:find("Motion%.lua$")) and d.frame:GetScript("OnUpdate") then stub.RunOnUpdate(d.frame, 0.5) end
        end
    end
    stub.RunTimers()
end

-- The differences of live and preview (parity.lua's sides) that known (rows as U.KNOWN's) does not name,
-- each name led by lead.
function World:compare(live, preview, known, lead)
    local out = {}
    live.unit, preview.unit = P.Screen(), P.Screen(self.ns.Workspace.Window().specimen)
    local a, b = P.Pieces(live), P.Pieces(preview)
    self.boxes = self.boxes or {}
    self.boxes[#self.boxes + 1] = { name = lead or "", at = S.bounds(preview, b) }
    if self.onLive then self.onLive(a) end
    for _, d in ipairs(P.Match(a, b)) do
        d = U.excused(self, nil, d, known or {})
        if d then
            d.name = (lead or "") .. d.name
            out[#out + 1] = d
        end
    end
    return out
end

-- The game function name answers f(...) from now on.
function World:answer(name, f)
    if self.spy then self.spy.game[name] = f else _G[name] = f end
end

-- What pieces of a side cover on the screen { left, right, top, bottom } in units (y up), their soft edges
-- left out.
function S.bounds(side, pieces)
    local at = P.Solver()(side.frames[1])
    local out
    for _, p in ipairs(at and pieces or {}) do
        if p.at[1] and p.kind ~= "motion" and not (p.name:find("shadow") or p.name:find("bloom") or p.name:find("[gG]low")
            or p.name:find("print.fade", 1, true)) then
            local x, y = at[1] + p.at[1] * side.unit, at[3] - p.at[2] * side.unit
            local r, b = x + p.at[3] * side.unit, y - p.at[4] * side.unit
            if not out then
                out = { x, r, y, b }
            else
                out = { math.min(out[1], x), math.max(out[2], r), math.max(out[3], y), math.min(out[4], b) }
            end
        end
    end
    return out
end

-- The parts of a preview that lie over each other, though each live one stands alone, and one drawn past the world.
function World:crowded()
    local out, boxes = {}, self.boxes or {}
    local world = P.Solver()(self.ns.Workspace.Window().world.frame)
    for i, a in ipairs(boxes) do
        if a.at and world and (a.at[1] < world[1] - 0.5 or a.at[2] > world[2] + 0.5 or a.at[3] > world[3] + 0.5 or a.at[4] < world[4] - 0.5) then
            out[#out + 1] = { name = a.name .. "whole", what = "past the world", live = "whole", preview = ("%.0f by %.0f in %.0f by %.0f"):format(
                a.at[2] - a.at[1], a.at[3] - a.at[4], world[2] - world[1], world[3] - world[4]) }
        end
        for j = i + 1, #boxes do
            local b = boxes[j]
            if a.at and b.at and a.at[1] < b.at[2] - 0.5 and b.at[1] < a.at[2] - 0.5 and a.at[4] < b.at[3] - 0.5 and b.at[4] < a.at[3] - 0.5 then
                out[#out + 1] = { name = a.name .. "and " .. b.name, what = "drawn over each other", live = "apart", preview = "over" }
            end
        end
    end
    return out
end

-- Notes the differences now under the words at.
function World:check(at)
    self.count = self.count + 1
    self.boxes = {}
    local d = self:diff()
    for _, x in ipairs(self:crowded()) do d[#d + 1] = x end
    if #d > 0 then self.found[#self.found + 1] = { at = at, d = d } end
end

-- Sweeps every control of tab of page id. left: { { pattern, reason }, ... } of "section / label" that rest
-- there or need another check; any other control never reached fails the test. setup(self) runs once the tab is open.
function World:whole(id, tab, left, setup)
    self:open(id, tab)
    if setup then setup(self) end
    local function told(key)
        for _, l in ipairs(left or {}) do if key:find(l[1]) then return true end end
        return false
    end
    local done = self:sweep(id, { only = function(e) return not told(e.section .. " / " .. e.label) end })
    for _, e in ipairs(self:controls()) do
        local key = e.section .. " / " .. e.label
        if not (done[key] or told(key)) then self.missed[#self.missed + 1] = (tab or "General") .. " / " .. key end
    end
end

-- Draws every state of list a with every state of list b: { words, function(w) }. Each is a page control set or
-- a Daylight UI setting written; nothing asks the preview to draw again.
function World:pairsOf(name, a, b)
    for _, x in ipairs(a) do
        x[2](self)
        for _, y in ipairs(b) do
            y[2](self)
            stub.RunTimers()
            self:check(("%s: %s, %s"):format(name, x[1], y[1]))
        end
    end
end

-- The preview's line under the world.
function World:note() return tostring(self.ns.Workspace.Window().inputs.note:GetText()) end

-- Each known row is told to the player under the open preview.
function World:told(known)
    for _, k in ipairs(known) do
        T.truthy(self:note():lower():find(k.said:lower(), 1, true), "under the preview: " .. k.name .. " (" .. self:note() .. ")")
    end
end

function World:clean(what)
    T.truthy(self.count > 0, "it compared something")
    T.eq(table.concat(self.missed, "; "), "", "a control was never reached")
    U.clean(self, what)
end

return S
