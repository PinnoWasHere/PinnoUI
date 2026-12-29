local U = require("unit_parity")
local P = require("parity")
local stub = require("stub")

-- The Portraits page's Player and Target sections against the live frames (unit_parity.lua), and its
-- General art against the portraits the live player frame draws for the same classes.

local function on(w)
    for _, k in ipairs({ "enabled", "player", "target" }) do w.ns.Daylight.SetOwn("portraits." .. k, true) end
end

for _, at in ipairs({ { "player", "Player" }, { "target", "Target" } }) do
    T.test("parity: every control of Portraits, " .. at[2], function()
        local w = U.load({ before = on })
        w:open("portraits", at[2])
        w:sweep(at[1])
        T.truthy(w.count > 15, "it swept something")
        U.clean(w, at[2])
    end)
end

-- The portrait alone, from its own box: the live player's, or art tile t's.
local function portrait(part, world)
    local box = part.Box()
    return P.Pieces({ frames = { box }, names = { box = box }, unit = P.Screen(world) })
end

T.test("parity: the weapons standing in on Portraits, Player are said under it", function()
    local w = U.load({ before = function(w)
        on(w)
        w:key("player", "swing.look", "lanes")
        w:key("player", "swing.attach", false)
        w:key("player", "swing.showIcon", true)
    end })
    w:open("portraits", "Player")
    local shown = 0
    for _, p in ipairs(P.Pieces(w:preview(w.ns.Workspace.PreviewOf().instance()))) do
        for _, art in pairs(w.ns.Media.WEAPON_SAMPLE) do if p.art and p.art:find(art, 1, true) then shown = shown + 1 end end
    end
    T.truthy(shown > 0, "the stand-in weapons are in sight")
    T.truthy(w:told():find("Weapon icons stand in", 1, true), "not said: " .. w:told())
end)

T.test("parity: General's creature has the edge of a live creature on the Target", function()
    local w = U.load({ before = on })
    w.ns.Daylight.SetOwn("portraits.targetSide", "right")
    w:open("portraits", "General")
    local live
    for _, p in ipairs(w:inst("target").Parts()) do live = p.Box and p or live end
    for _, v in ipairs({ "class", "ivory", "custom" }) do
        w:put("portraits", "General", "Edge color", v)
        w:tick(2)
        local d = {}
        for _, x in ipairs(P.Match(portrait(live), portrait(w.ns.WorkspaceGroupPreview.Art()[5].part, w.ns.Workspace.Window().specimen))) do

            -- The creature's own picture is the game's; every other piece counts in full (U.KNOWN).

            x.name = "housing." .. x.name:match("[^.]*$")
            d[#d + 1] = U.excused(w, "target", x, U.KNOWN)
        end
        T.eq(#d, 0, v .. ":\n" .. P.Text(d, 6))
    end
end)

T.test("parity: General's art is the portrait the player frame draws for that class", function()
    for i, class in ipairs({ "SHAMAN", "PALADIN", "WARRIOR", "ROGUE" }) do
        local w = U.load({ class = class, before = on })
        w:open("portraits", "General")
        local GP = w.ns.WorkspaceGroupPreview
        local side = GP.ART[i][2]
        w.ns.Daylight.SetOwn("portraits.playerSide", side)
        local live
        for _, p in ipairs(w:inst("player").Parts()) do live = p.Box and p or live end
        local function check(what)
            w:tick(2)
            local d = P.Match(portrait(live), portrait(GP.Art()[i].part, w.ns.Workspace.Window().specimen))
            T.eq(#d, 0, class .. ", " .. what .. ":\n" .. P.Text(d, 6))
        end
        check("as it opens")
        for _, e in ipairs(w:controls()) do
            local was = e.c.o.get()
            if type(was) == "table" then was = { was[1], was[2], was[3] } end
            for _, v in ipairs(U.values(e.c)) do
                e.c.o.set(v[1])
                check(e.label .. " = " .. v[2])
            end
            e.c.o.set(was)
        end
        T.eq(#stub.errors, 0, tostring(stub.errors[1]))
    end
end)
