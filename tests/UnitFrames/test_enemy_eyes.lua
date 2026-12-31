local stub = require("stub")
local W = require("target_world")

-- The eyes an enemy shows, by its creature type. In a raid the client hides both of UnitCreatureType's answers (seen in game
-- on Forever, 2026-12-30: issecretvalue is true for the name and for the id, and the id's type is number).

local NAMES = { "Beast", "Dragonkin", "Demon", "Elemental", "Giant", "Undead", "Humanoid", "Critter", "Mechanical", "Not specified",
    "Totem", "Non-combat Pet", "Gas Cloud", "Wild Pet", "Aberration" }

-- Targets an enemy of creature type id, with more of its answers in o, and returns the namespace and its panel's painted textures.
local function target(id, hidden, o)
    local _, ns = W.load({ target = W.mob(o or {}), before = function()
        local was = rawget(_G, "UnitCreatureType")
        stub.onReset = stub.onReset or {}
        table.insert(stub.onReset, function() _G.UnitCreatureType = was end)
        _G.UnitCreatureType = function(u)
            if u ~= "target" then return nil end
            if hidden then return stub.Secret(NAMES[id]), stub.Secret(id) end
            return NAMES[id], id
        end
    end })
    local pane
    for _, part in ipairs(ns.Player.Target.Parts()) do
        local panel = part.Panel and part.Panel()
        if type(panel) == "table" and panel.panes then pane = panel.panes[1] end
    end
    T.truthy(pane, "the target has its eye panel")
    return ns, pane
end

T.test("enemy eyes: a hidden creature type goes to the client, which picks its cell", function()
    for id = 1, 15 do
        local ns, pane = target(id, true)
        local art = ns.Style.EYES.art.HIDDEN
        for _, t in ipairs({ pane.art, pane.dots }) do
            T.eq(t.__texture, ns.Media.EYES .. "HIDDEN.blp", NAMES[id])
            T.truthy(issecretvalue(t.__cell), "the hidden id is handed on unread")
            T.eq(stub.Plain(t.__cell), id)
            T.deq({ unpack(t.__sheet) }, { art.rows, art.cols, art.w, art.h })
        end
    end
end)

-- The face each creature type shows, as owner approved them (2026-12-30).
local FACES = { "BEAST", "DRAGON", "DEMON", "ELEMENTAL", "GIANT", "UNDEAD", "HUMANOID", "CRITTER", "MECHANICAL", "UNKNOWN",
    "TOTEM", "CRITTER", "ELEMENTAL", "CRITTER", "ABERRATION" }

T.test("enemy eyes: each creature type shows its own, and only a humanoid the human eyes", function()
    for id = 1, 15 do
        local ns, pane = target(id, false)
        T.eq(pane.art.__texture, ns.Media.EYES .. FACES[id] .. ".tga", NAMES[id])
    end
end)

T.test("enemy eyes: an enemy the game gives no type shows the unknown one's", function()
    local ns, pane = target(nil, false)
    T.eq(pane.art.__texture, ns.Media.EYES .. "UNKNOWN.tga")
end)

-- The game calls a raid boss elite. Chillhowl showed the beast's eyes that way (owner, 2026-12-30).
T.test("enemy eyes: every boss has the boss's own with its type hidden", function()
    for name, o in pairs({
        ["a world boss"] = { classification = "worldboss" },
        ["a raid boss"] = { classification = "elite", level = -1 },
        ["a raid boss with its level hidden"] = { classification = "elite", level = stub.Secret(-1), boss = true },
        ["a raid boss with its rank hidden too"] = { classification = stub.Secret("elite"), level = stub.Secret(-1), boss = true },
    }) do
        local ns, pane = target(1, true, o)
        T.eq(pane.art.__texture, ns.Media.EYES .. "BOSS.tga", name)
    end
    local ns, pane = target(1, false, { classification = "elite", level = 60 })
    T.eq(pane.art.__texture, ns.Media.EYES .. "BEAST.tga", "an elite is no boss")
end)

T.test("enemy eyes: a plain picture after a hidden one is whole again", function()
    local ns, pane = target(4, true)
    _G.UnitCreatureType = function() return "Beast", 1 end
    W.retarget(W.mob({ name = "Wolf", guid = "Creature-0-1-1-1-2-0000WOLF" }))
    T.eq(pane.art.__texture, ns.Media.EYES .. "BEAST.tga")
    T.deq({ pane.art:GetTexCoord() }, { 1, 0, 0, 1 }, "mirrored, not a cell")
end)

T.test("enemy eyes: the sheet has a cell for every type, at the size it is read with", function()
    local _, ns = W.load({ target = W.mob() })
    local art = ns.Style.EYES.art.HIDDEN
    local fh = assert(io.open(stub.PLUGIN_DIR .. "Media/Eyes/HIDDEN.blp", "rb"))
    local head, n = fh:read(20), fh:seek("end")
    fh:close()
    local w, h = head:byte(13) + 256 * head:byte(14), head:byte(17) + 256 * head:byte(18)
    T.eq(head:sub(1, 4), "BLP2")
    T.deq({ w, h }, { art.cols * art.w, art.rows * art.h })
    T.eq(n, 148 + 1024 + w * h / 2, "half a byte a pixel")
    T.deq(ns.Eyes.TYPES, FACES)
end)
