local stub = require("stub")

-- Former.lua: a profile saved before the comic look takes the new look and keeps what the player set.

local function load()
    local _, ns = stub.LoadPlugin({ module = true })
    return ns
end

local function world(settings)
    local ns = load()
    ns.Former.Bring(settings)
    return ns
end
local GRAPHITE = { 0.20392156862745, 0.24313725490196, 0.25098039215686 }

T.test("former: a filled former default goes, so the setting follows the new one", function()
    local party = { ["rim.source"] = "class", ["rim.size"] = 1.5, ["well.color"] = { 0.10196078431373, 0.12549019607843, 0.13333333333333 } }
    world({ instances = { party = party } })
    T.eq(next(party), nil, "nothing of the old look is left")
end)

T.test("former: a frame with the first body takes the present one, and another power strip stays", function()
    local player = { architecture = "porcelain", ["cast.look"] = "porcelain", ["power.look"] = "porcelain" }
    local target = { ["power.look"] = "D", ["power.inset.h"] = 9 }
    local s = { comic = 1, instances = { player = player, target = target } }
    local ns = world(s)
    for _, key in ipairs({ "architecture", "cast.look", "power.look" }) do
        T.eq(rawget(player, key), nil, key)
        T.eq(player.retired[key], "porcelain", key .. " is kept aside")
    end
    T.eq(target["power.look"] .. target["power.inset.h"], "D9")
    player.architecture = "porcelain"
    ns.Former.Bring(s)
    T.eq(player.architecture, "porcelain", "once for each profile")
end)

T.test("former: what the player set stays exactly", function()
    local s = { instances = { party = { ["percent.size"] = 21, width = 300 }, player = { w = 290 } },
        portraits = { partySize = 60 } }
    world(s)
    T.eq(s.instances.party["percent.size"], 21, "a size")
    T.eq(s.instances.party.width, 300, "a width")
    T.eq(s.instances.player.w, 290, "the player's width")
    T.eq(s.portraits.partySize, 60, "a badge size")
end)

T.test("former: a module's color saved in part never mixes two looks", function()
    local ns = load()
    local now = ns.DEFAULTS.plates.levelWellColor
    local plates = { levelWellColor = { now[1], 0.17254901960784, 0.18823529411765 } }
    ns.Former.Bring({ plates = plates })
    T.eq(table.concat(plates.levelWellColor, " "), table.concat(now, " "), "the old default becomes the new one")

    -- The player's red over the former default's green and blue, which Daylight UI left out.

    local edge = ns.DEFAULTS.totems.edgeColor
    local totems = { edgeColor = { 0.9, edge[2], edge[3] } }
    ns.Former.Bring({ totems = totems })
    T.near(totems.edgeColor[1], 0.9, 1e-6, "the player's part")
    T.near(totems.edgeColor[2], GRAPHITE[2], 1e-6, "the part left out, green")
    T.near(totems.edgeColor[3], GRAPHITE[3], 1e-6, "the part left out, blue")
end)

T.test("former: a color the former source kept off the screen goes, one that showed stays", function()
    local RED = { 1, 0, 0 }
    local function red() return { 1, 0, 0 } end
    local s = { tooltips = { borderColor = red() }, xp = {}, minimap = { mapBorderColor = "class", mapBorderCustom = red() },
        windows = { borderSource = "custom", borderColor = red(), buttonEdgeColor = red() },
        portraits = { edgeColor = red() },
        plates = { edgeSource = "custom", edgeCustom = red(), target = { edgeCustom = red() }, other = { edgeSource = "pair", edgeCustom = red() } },
        instances = {
            player = { ["border.color"] = red(), ["castRim.source"] = "state", ["castRim.custom"] = red(), ["castTime.source"] = "custom",
                ["castTime.custom"] = red(), ["rail.border.source"] = "custom", ["rail.border.color"] = red() },
            target = { ["castTime.stateInk"] = true, ["castTime.source"] = "custom", ["castTime.custom"] = red() },
            party = { ["percent.color"] = red(), ["rim.source"] = "graphite", ["rim.color"] = red() },
            raid10 = { ["percent.source"] = "classdark", ["percent.color"] = red() },
            chat = { ["window.border.color"] = red() }, xp = { borderCustom = red() }, general = { ["panel.borderColor"] = red() },
        } }
    local ns = world(s)
    local I = s.instances
    T.isnil(s.tooltips.borderColor, "tooltips")
    T.isnil(s.minimap.mapBorderCustom, "the map")
    T.deq(s.windows.buttonEdgeColor, ns.DEFAULTS.windows.buttonEdgeColor, "the window buttons' new default")
    T.isnil(s.plates.other.edgeCustom, "a nameplate set")
    T.isnil(I.player["border.color"], "the body's border")
    T.isnil(I.player["castRim.custom"], "the cast's rim")
    T.isnil(I.target["castTime.custom"], "a time in the state's color")
    T.isnil(I.raid10["percent.color"], "a percent dark in its fill's color")
    T.isnil(I.chat["window.border.color"], "the chat")
    T.isnil(I.xp.borderCustom, "the experience bar")
    T.isnil(I.general["panel.borderColor"], "the panels' shared one")

    T.deq(s.windows.borderColor, RED, "a source the player set")
    T.deq(s.plates.edgeCustom, RED, "the nameplates'")
    T.deq(s.plates.target.edgeCustom, RED, "a set under the nameplates' own source")
    T.deq(I.player["castTime.custom"], RED, "a time that had left the state's color")
    T.deq(I.player["rail.border.color"], RED, "a rail's border")
    T.deq(I.party["percent.color"], RED, "a member's percent takes a color once it has one")
    T.deq(I.party["rim.color"], RED, "a source that hides it still")
    T.deq(s.portraits.edgeColor, RED, "a portrait's, hidden still")
end)

T.test("former: a unit's own former default comes before the shared one, and other stores are left alone", function()
    local s = { instances = { target = { ["border.source"] = "class" }, ["meter_main"] = { ["border.size"] = 1.25, w = 394 },
        elsewhere = { ["border.source"] = "class" } } }
    world(s)
    T.eq(s.instances.target["border.source"], nil, "the target")
    T.eq(s.instances.meter_main["border.size"], nil, "a meter window")
    T.eq(s.instances.meter_main.w, 394, "its width")
    T.eq(s.instances.elsewhere["border.source"], "class", "a store PenUltimate UI does not know")
end)

T.test("former: the group frames' former defaults are their own, so a size the player set at a unit frame's stays", function()
    local s = { instances = { party = { ["rail.name.size"] = 15, ["percent.size"] = 14 }, raid10 = { ["percent.size"] = 17.5 } } }
    world(s)
    T.eq(s.instances.party["rail.name.size"], 15, "the party's name size")
    T.eq(s.instances.party["percent.size"], nil, "its former percent size goes")
    T.eq(s.instances.raid10["percent.size"], 17.5, "the raid's percent size")
end)

T.test("former: it runs once, so an old value picked under the new look stays", function()
    local s = { instances = { party = {} } }
    local ns = world(s)
    s.instances.party["rim.source"] = "class"
    ns.Former.Bring(s)
    T.eq(s.instances.party["rim.source"], "class", "the pick")
end)

T.test("former: an amount the player placed stays at its height, clear of the slanted end", function()
    local s = { instances = { player = { ["amount.align"] = "LEFT", ["amount.x"] = -21, ["amount.y"] = -28 }, target = {} } }
    local ns = world(s)
    local now, REF, p = ns.Player.TEXT_V2.amount, ns.Player.REF, s.instances.player
    T.eq(p["amount.x"], 0, "no nearer to the end than the present place")
    T.near(now.base - p["amount.y"] * REF, -10 + 28 * REF, 1e-6, "its baseline, px down")
    T.eq(next(s.instances.target), nil, "an amount nobody placed takes the new place")

    local far = { instances = { player = { ["amount.align"] = "LEFT", ["amount.x"] = 40 } } }
    ns.Former.Bring(far)
    T.near(now.inset + far.instances.player["amount.x"] * REF, 34 + 40 * REF, 1e-6, "further in, at its spot")
end)
