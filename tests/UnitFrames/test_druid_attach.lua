local stub = require("stub")
local L = require("druid_parity")
local P = require("parity")

-- The attached druid bars hang on PenUltimate UI's Player while it stands in for Daylight UI's (Druid.lua, docs/tasks/p2-druid-attach.yaml), dressed
-- or not: under its power, cast bar and swing timer, or over it, at its width, scale, layer and fade, and back on Daylight UI's own
-- frame when it goes.

local function clean() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

local function shown(w)
    local out = {}
    for _, r in ipairs(w.bars.Rows()) do if r.on then out[#out + 1] = r end end
    return out
end

local function frameOf(w) return w.ns.Player.Frame().frame end

-- How far the first shown row's top is under frame's bottom, in screen units, and the row's edges beside the frame's.
local function under(w, frame)
    local at = P.Solver()
    local r, f = at(shown(w)[1]), at(frame)
    return f[4] - r[3], r, f
end

local function set(w, key, v)
    T.truthy(w.ns.Player.Set(key, v), "the write of " .. key)
    w:tick(1)
end

-- How far below the frame its own content reaches, in screen units. follows() answers how far under its top the rows start.
local function foot(w) return select(2, w.ns.Player.Production.Room()) * frameOf(w):GetEffectiveScale() end

local function follows(w, what)
    local gap, r, f = under(w, frameOf(w))
    local want = foot(w) + 2 * w.bars.Holder():GetEffectiveScale()
    T.near(gap, want, 0.6, what .. ": the gap under the Player's own content")
    T.near(r[1], f[1], 1e-6, what .. ": from its left end")
    T.near(r[2], f[2], 1e-6, what .. ": to its right end")
    return f[3] - r[3]
end

for _, dress in ipairs({ true, false }) do
    T.test("druid attach: under PenUltimate UI's Player at its width, scale and place, dressing " .. (dress and "on" or "off"), function()
        local w = L.load({ dress = dress })
        T.eq(#shown(w), 2, "fixture: a caster's rage and energy")
        local first = follows(w, "at login")
        set(w, "cast.height", 40)
        local low = follows(w, "a taller cast bar")
        T.truthy(low > first + 5, "the rows moved down with it")
        set(w, "cast.at", "free")
        T.truthy(follows(w, "a cast bar on its own") < low - 5, "and up without it")
        set(w, "w", 420)
        follows(w, "a wider frame")
        w.DUI.Movers.SetPieceScale(w.ns.Layout.MoverKey("player"), 1.5)
        w:tick(1)
        T.near(shown(w)[1]:GetEffectiveScale(), frameOf(w):GetEffectiveScale(), 1e-6, "at the frame's scale")
        follows(w, "a larger frame")
        T.eq(w.bars.Holder():GetFrameStrata(), frameOf(w):GetFrameStrata() or "MEDIUM", "on its layer")
        clean()
    end)
end

T.test("druid attach: the Player off gives the stack back to Daylight UI's own frame; on again takes it", function()
    local w = L.load({ player = false })
    local own = w.UF.frames.player
    local _, home = shown(w)[1]:GetPoint(1)
    T.eq(home, own, "fixture: Daylight UI hangs the rows on its own frame")
    local function pieces()
        for _, p in ipairs(own.pieces) do if p == w.bars.Holder() then return true end end
        return false
    end
    T.truthy(pieces(), "fixture: they fade with it")
    local function on(v)
        w.ns.Daylight.SetOwn("player.enabled", v)
        w:tick(3)
    end
    on(true)
    follows(w, "on")
    T.falsy(pieces(), "Daylight UI's player no longer fades them")
    T.eq(w.ns.Player.Production.GuestKids()[1], w.bars.Holder(), "PenUltimate UI's does")
    w.DUI.Movers.SetPieceScale(w.ns.Layout.MoverKey("player"), 1.5)
    w:tick(1)
    on(false)
    _, home = shown(w)[1]:GetPoint(1)
    T.eq(home, own, "back on Daylight UI's frame")
    T.eq(w.bars.Holder():GetScale(), 1, "at its scale")
    T.eq(w.bars.Holder():GetAlpha(), 1)
    T.truthy(pieces(), "and in its fade")
    T.eq(#w.ns.Player.Production.GuestKids(), 0)
    on(true)
    follows(w, "on again")
    clean()
end)

T.test("druid attach: over the frame and as form icons, the stack is clear of the Player's texts and rails", function()
    local w = L.load({ over = { layout = "over" } })
    local at = P.Solver()
    for _, layout in ipairs({ "over", "pills" }) do
        w.DUI:Set("UnitFrames", "druid.layout", layout)
        w:tick(1)
        at = P.Solver()
        local frame, holder = at(frameOf(w)), at(w.bars.Holder())
        local head = math.max((w.ns.Player.Production.Room()), w.ns.Player.Production.RailTop()) * frameOf(w):GetEffectiveScale()
        T.truthy(head > 0, "fixture: the frame has texts or rails over it")
        T.truthy(holder[4] > frame[3] + head, layout .. ": over them")
        T.truthy(holder[1] >= frame[1] - 1e-6 and holder[2] <= frame[2] + 1e-6 or layout == "pills", layout .. ": along the frame")
    end
    clean()
end)

T.test("druid attach: a detached stack stays where the player put it, and fades with PenUltimate UI's Player", function()
    local w = L.load({ over = { attach = false } })
    w.ns.Daylight.Mover.SetExact(w.ns.Daylight.DruidBars.MOVER, 100, -50)
    w:tick(1)
    local _, rel, _, x, y = w.bars.Holder():GetPoint(1)
    T.eq(rel, UIParent)
    set(w, "cast.height", 40)
    local _, _, _, x2, y2 = w.bars.Holder():GetPoint(1)
    T.eq(x2, x)
    T.eq(y2, y, "the Player's cast bar moves it no more")
    T.eq(w.ns.Player.Production.GuestKids()[1], w.bars.Holder())
    clean()
end)

T.test("druid attach: the Player's aura rows clear the stack, and take the room back when it goes", function()
    local w = L.load()
    local asked = {}
    local PA = w.ns.PlayerAuras.For("player", "player")
    local below = PA.Below
    PA.Below = function(foot_, ...)
        asked[#asked + 1] = foot_
        return below(foot_, ...)
    end
    w.ns.Player.Production.AuraRoom()
    local own = select(2, w.ns.Player.Production.Room())
    local with = asked[#asked]
    local tall = 0
    for _, r in ipairs(shown(w)) do tall = tall + r:GetHeight() end
    T.truthy(with >= own + tall, "their room starts under the rows")
    w.DUI:Set("UnitFrames", "druid.enabled", false)
    w:tick(1)
    T.near(asked[#asked], own, 1e-6, "no rows, no room")
    PA.Below = below
    clean()
end)

T.test("druid attach: a shift in a fight hangs the new rows on the Player at once", function()
    local w = L.load()
    stub.EnterCombat()
    for _, form in ipairs({ "cat", "bear", "caster" }) do
        w:shift(form)
        follows(w, form .. " in a fight")
    end
    stub.LeaveCombat()
    w:tick(1)
    clean()
end)

-- == Daylight UI's look, hung under PenUltimate UI's Player ==

-- What is seen of the textures in list, { l, r, t, b } in screen units, the masks of an angled end (m.cutting, Style.lua) taken
-- off, and how many of those there are.
local function drawn(at, list)
    local out, angled = nil, 0
    for _, tex in ipairs(list) do
        local t = at(tex)
        if tex:IsShown() and t then
            local l, r = t[1], t[2]
            for _, m in ipairs(rawget(tex, "__masks") or {}) do
                if m.cutting then
                    local box = at(m)
                    angled = angled + 1
                    if (m:GetPoint(1)):find("RIGHT") then r = math.min(r, box[2]) else l = math.max(l, box[1]) end
                end
            end
            if r > l then
                out = out or { l, r, t[3], t[4] }
                out = { math.min(out[1], l), math.max(out[2], r), math.max(out[3], t[3]), math.min(out[4], t[4]) }
            end
        end
    end
    return out or { 0, 0, 0, 0 }, angled
end

-- Each shown row's border reaches its four sides, its background and its full fill the border's inside, all with square ends.
local function whole(w, what)
    T.eq(#shown(w), 2, what .. ": both rows")
    for _, r in ipairs(shown(w)) do
        local name = what .. ", " .. r.power.key
        local shell = w.DUI.Style.GetShell(r)
        T.truthy(shell:IsShown(), name .. ": Daylight UI's shell")
        local border = {}
        for _, tex in pairs(shell.border) do border[#border + 1] = tex end
        local _, most = r.bar:GetMinMaxValues()
        local v = r.bar:GetValue()
        r.bar:SetValue(most)
        local at = P.Solver()
        local row = at(r)
        local edge = -select(5, r.bar:GetPoint(1)) * r:GetEffectiveScale()
        T.truthy(edge > 0, name .. ": fixture: a border")
        local inside = { row[1] + edge, row[2] - edge, row[3] - edge, row[4] + edge }
        for _, x in ipairs({ { "border", border, row }, { "background", { shell.bg }, inside },
            { "fill", { r.bar:GetStatusBarTexture() }, inside } }) do
            local box, angled = drawn(at, x[2])
            for i, side in ipairs({ "left", "right", "top", "bottom" }) do T.near(box[i], x[3][i], 0.01, name .. ": the " .. x[1] .. "'s " .. side) end
            T.eq(angled, 0, name .. ": the " .. x[1] .. "'s ends are square")
        end
        r.bar:SetValue(v)
    end
end

T.test("druid attach: undressed, hung rows are whole with square ends at every slant, lean, paint, size and fill direction", function()
    local w = L.load({ dress = false })
    whole(w, "as shipped")
    local function theirs(key, v)
        w.DUI:Set("UnitFrames", key, v)
        w:tick(1)
        if key ~= "druid.layout" or v == "under" then whole(w, key .. " " .. tostring(v)) end
    end
    theirs("player.slantOuter", true)
    theirs("player.slantUnder", true)
    theirs("player.slantUnderOuter", true)
    theirs("player.slant", false)
    theirs("player.slant", true)
    theirs("player.ownAngle", true)
    theirs("player.lean", 0.6)
    theirs("player.reverseFill", true)
    theirs("druid.height", 20)
    theirs("druid.shell.own", true)
    theirs("druid.shell.borderPx", 3)
    theirs("druid.fill", "plain")
    theirs("druid.layout", "over")
    theirs("druid.layout", "under")
    w.DUI.Style.RepaintAll()
    whole(w, "a repaint of all")
    set(w, "w", 420)
    whole(w, "a wider Player")
    w.DUI.Movers.SetPieceScale(w.ns.Layout.MoverKey("player"), 1.5)
    w:tick(1)
    whole(w, "a larger one")
    w.ns.Player.Frame().power:SetReverseFill(true)
    w.ns.Daylight.DruidBars.Relayout()
    T.eq(shown(w)[1].bar:GetReverseFill(), true, "fixture: filling from the right")
    whole(w, "filled from the right")
    clean()
end)

-- What the stack draws, and each row's level and its parts'.
local function record(w)
    local s, levels = { frames = {}, names = {} }, {}
    for _, r in ipairs(w.bars.Rows()) do
        levels[#levels + 1] = ("%s %d bar %d faint %d over %d"):format(r.power.key, r:GetFrameLevel(), r.bar:GetFrameLevel(),
            r.faint:GetFrameLevel(), r.over:GetFrameLevel())
        if r.on then
            s.frames[#s.frames + 1] = r
            s.names[r.power.key] = r
        end
    end
    return P.Pieces(s), table.concat(levels, "; ")
end

T.test("druid attach: the Player or PenUltimate UI off gives the hung rows back as Daylight UI drew them, at their levels", function()
    local w = L.load({ player = false, dress = false, over = { layout = "over" } })
    w.DUI:Set("UnitFrames", "druid.layout", "under")   -- hung from login, Daylight UI's faint part has no place
    w.DUI:Set("UnitFrames", "player.slantOuter", true)
    w:tick(1)
    local before, levels = record(w)
    T.truthy(w.DUI.Style.GetSlant(shown(w)[1]).side, "fixture: Daylight UI angles them")
    local function put(key, v)
        w.ns.Daylight.SetOwn(key, v)
        w:tick(3)
    end
    local function back(what)
        local now, at = record(w)
        T.eq(P.Text(P.Match(before, now), 6), "", what)
        T.eq(at, levels, what .. ": the levels")
    end
    local player, dress = "player.enabled", "druidBars.enabled"
    for _, way in ipairs({ { player, player }, { dress, dress }, { player, dress, dress, player }, { player, dress, player, dress },
        { dress, player, dress, player }, { dress, player, player, dress } }) do
        local on = {}
        for _, key in ipairs(way) do
            on[key] = not on[key]
            put(key, on[key])
        end
        back(table.concat(way, ", "))
    end
    put(player, true)
    put(dress, true)
    put("enabled", false)
    back("PenUltimate UI off")
    clean()
end)

T.test("druid attach: the dressing off while hung on the Player leaves the rows whole, one level over their holder", function()
    local w = L.load({ player = false, dress = false })
    local holder = w.bars.Holder()
    local step = shown(w)[1]:GetFrameLevel() - holder:GetFrameLevel()
    for _, v in ipairs({ { "druidBars", true }, { "player", true }, { "druidBars", false } }) do
        w.ns.Daylight.SetOwn(v[1] .. ".enabled", v[2])
        w:tick(3)
    end
    for _, r in ipairs(shown(w)) do T.eq(r:GetFrameLevel() - holder:GetFrameLevel(), step, r.power.key) end
    whole(w, "undressed again")
    clean()
end)
