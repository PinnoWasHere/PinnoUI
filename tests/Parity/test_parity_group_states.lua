local G = require("group_parity")
local U = require("unit_parity")
local P = require("parity")
local stub = require("stub")

-- What the group previews draw past a control's value: Settings opened while a state already holds,
-- a class picked on another page, and the art of the Portraits page.

local function same(w, what)
    local d = w:diff()
    T.eq(#d, 0, what .. ":\n" .. P.Text(d, 8))
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end

T.test("parity: Party and Raid opened in a fight draw what the live group shows", function()
    for _, raid in ipairs({ false, true }) do
        local w = G.load({ raid = raid, before = function(w)
            if raid then return end
            w:key("showPlayer", true)
        end })
        w.ns.Workspace.Close()
        w.DUI:Set("UnitFrames", "colors.healAbsorbs", true)
        w:tick(1)
        w:open(w.id, "States")
        w:diff()
        w.ns.Workspace.Close()
        stub.EnterCombat()
        for _, tab in ipairs({ "General", "Auras", "States" }) do
            w:open(w.id, tab)
            same(w, w.id .. " " .. tab)
        end
        stub.LeaveCombat()
        same(w, w.id .. " after it")
    end
end)

-- The preview's tiles as pieces.
local function drawn(w) return P.Pieces(w:drawn()) end

T.test("parity: a fight holds back none of what the Party's and Raid's aura rows take from a setting", function()
    for _, raid in ipairs({ false, true }) do
        local w = G.load({ raid = raid, before = function(w)
            w:key("buff.count", 3)
            w:key("debuff.count", 2)
            w:key("auraLook.style", "quiet")                -- the look that takes the text sizes
            w:key("debuff.timer", true)
        end })
        w:open(w.id, "Auras")
        same(w, "before")
        local function sets(put)
            put("Buff time size", 22)
            put("Debuff time size", 9)
            put("Stack size", 20)
            put("Buff outline size", 3)
        end
        stub.EnterCombat()
        sets(function(label, v) w:put(w.id, "Auras", label, v) end)
        local inFight = drawn(w)
        stub.LeaveCombat()
        stub.RunTimers()
        local after = P.Match(inFight, drawn(w))
        T.eq(#after, 0, w.id .. ", at its end nothing more is drawn:\n" .. P.Text(after, 6))
        same(w, w.id .. " after it")
    end
end)

T.test("parity: a Raid preview shown smaller keeps its icons' lines through a fight's end", function()
    local w = G.load({ raid = true, before = function(w) w:key("height", 60) end })     -- too tall for the page at 200%
    w.ns.Daylight.Mover.SetPieceScale(w.ns.Layout.MoverKey(w.ns.Raid.Mover(w.ns.Raid.Editing())), 2)
    w:open("raid", "Auras")
    stub.EnterCombat()
    w:put("raid", "Auras", "Buff count", 3)
    w:frames()
    T.truthy(w.ns.Workspace.Window().specimen:GetScale() < 1, "shown smaller")
    local before = drawn(w)
    stub.LeaveCombat()
    stub.RunTimers()
    local d = P.Match(before, drawn(w))
    T.eq(#d, 0, P.Text(d, 6))
    same(w, "after it")
end)

T.test("parity: Daylight UI's style repaint leaves the icons' borders whole px of the live scale", function()
    local w = G.load({ raid = true, before = function(w) w:key("buff.count", 3) end })
    w.ns.Daylight.Mover.SetPieceScale(w.ns.Layout.MoverKey(w.ns.Raid.Mover(w.ns.Raid.Editing())), 2)
    w:open("raid", "Auras")
    same(w, "before")
    for _, set in ipairs({ { "borderColor", "class" }, { "shadowAlpha", 0.8 }, { "glow", "neon" } }) do
        w.DUI:Set("general", set[1], set[2])
        stub.RunTimers()
        same(w, set[1])
    end
end)

T.test("parity: the Raid preview takes the scale of the size the page edits", function()
    local w = G.load({ raid = true })
    for n, v in pairs({ [10] = 0.7, [20] = 1, [40] = 1.4 }) do
        w.ns.Daylight.Mover.SetPieceScale(w.ns.Layout.MoverKey(w.ns.Raid.Mover(n)), v)
    end
    w:open("raid", "General")
    for _, n in ipairs({ 10, 40, 20 }) do
        w:put("raid", "General", "Raid size", n)
        stub.RunTimers()
        same(w, "raid " .. n)
    end
end)

T.test("parity: a raid that grows left or up fits its world as one that grows right and down does", function()
    local w = G.load({ raid = true })
    w.ns.Daylight.Mover.SetPieceScale(w.ns.Layout.MoverKey(w.ns.Raid.Mover(w.ns.Raid.Editing())), 2)
    w.ns.Daylight.Mover.SetPieceScale(w.ns.Layout.MoverKey(w.ns.Workspace.KEY), 0.5)
    w:put("raid", "General", "Width", 160)
    w:put("raid", "General", "Member spacing", 30)
    w:put("raid", "General", "Layout", "rows")
    local scale
    for _, at in ipairs({ { "right", "down" }, { "left", "down" }, { "right", "up" }, { "left", "up" } }) do
        w:put("raid", "General", "Grow horizontally", at[1])
        w:put("raid", "General", "Grow vertically", at[2])
        stub.RunTimers()
        local how, world = at[1] .. " " .. at[2], w.ns.Workspace.Window().specimen
        scale = scale or world:GetScale()
        T.near(world:GetScale(), scale, 0.006, how .. ": the same fit")
        local rect = P.Solver()
        local box = rect(world)
        for _, tile in pairs(w:group().tiles) do
            local r = tile.Frame().frame:IsVisible() and rect(tile.Frame().frame)
            if r then T.truthy(r[1] >= box[1] and r[2] <= box[2] and r[3] <= box[3] and r[4] >= box[4], how .. ": a member past the world") end
        end
    end
    T.truthy(scale < 1, "shown smaller")
end)

T.test("parity: the Party page follows a portrait set in a fight through Daylight UI's own queue", function()
    local w = G.load({ before = function(w) w.ns.Daylight.SetOwn("portraits.enabled", true) end })
    w:open("party", "General")
    same(w, "before")
    local function size()
        for _, p in ipairs(w.ns.Party.Tile(1).Parts()) do if p.Box then return p.Box():GetWidth() end end
    end
    local was = size()
    w.ns.Workspace.Close()
    stub.EnterCombat()
    w.ns.Daylight.SetOwn("portraits.partySize", 80)
    w:open("party", "General")
    T.near(size(), was, 1e-6, "the live frame waits for the fight's end")
    stub.LeaveCombat()
    stub.RunTimers()
    T.truthy(size() > was + 1, "and then takes the size")
    same(w, "after the fight")
end)

T.test("parity: Ironfell takes a state only while no other member in sight has it", function()
    local w = G.load({ before = function(w) w:key("showPlayer", true) end })
    w:put("party", "Cast", "Start", { 0.2, 0.4, 0.9 }, "Completed")
    local function state() return w.members[3].fx.castState or "normal" end
    T.eq(state(), "normal", "yourself shows Completed")
    same(w, "yourself shown")
    w:put("party", "General", "Show yourself", false)
    w:open("party", "Cast")
    T.eq(state(), "completed", "nobody else shows it")
    same(w, "yourself hidden")
    w:put("party", "Dispel", "Curse", { 0.2, 0.4, 0.9 })
    T.eq(w.members[3].fx.Auras(true)[1].dispel, "Bleed", "Briscol has a curse")
    w:put("party", "Dispel", "Disease", { 0.2, 0.4, 0.9 })
    T.eq(w.members[3].fx.Auras(true)[1].dispel, "Disease", "yourself had it")
end)

T.test("parity: a held Portraits slider and its release draw the same", function()
    T.eq(G.held(G.load({ page = "portraits" }), { "Party" }), "")
end)

-- The bevel size is the bevel shape's own, the outer line the other shapes'.
T.test("parity: the General portrait settings on the party", function()
    local load = G.load
    G.load = function(o)
        local w = load(o)
        local put, ships = w.put, w.ns.Get("portraits.shape")
        w.put = function(self, id, tab, label, ...)
            local shape = label == "Bevel size (px)" and "bevel" or label:find("^Outer line") and ships
            if shape and w.ns.Get("portraits.shape") ~= shape then
                w.ns.Daylight.SetOwn("portraits.shape", shape)
                self.page = nil
            end
            return put(self, id, tab, label, ...)
        end
        return w
    end
    local ok, w = pcall(G.general)
    G.load = load
    if not ok then error(w, 0) end
    U.clean(w, "portraits General")
end)

T.test("parity: a member drawn otherwise is caught", function()
    local w = G.load()
    w:open("party", "General")
    same(w, "as it opens")
    local tile = w.members[1].fx
    w:group().tiles[tile].Frame().health:SetAlpha(0.5)
    T.truthy(#w:diff() > 0, "a faded body")
end)

T.test("parity: what a group preview cannot draw is said under it", function()
    for _, o in ipairs({ {}, { raid = true }, { page = "portraits" } }) do
        local w = G.load(o)
        local told = w:told()
        for _, k in ipairs(G.KNOWN) do T.truthy(told:find(k.said, 1, true), k.name .. " is not said: " .. told) end
    end
end)
