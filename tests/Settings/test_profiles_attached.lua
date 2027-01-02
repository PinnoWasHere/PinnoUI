local stub = require("stub")
local W = require("profiles_world")

-- What a look carries, setting by setting (PenUltimateUI/Settings/Profiles.lua carries). profiles_frames.lua compares the screen.

local function errors() T.eq(table.concat(stub.errors, "\n"), "", "no Lua error") end

-- The settings of now with the look of a profile that holds change(settings), after the reload.
local function under(change, live)
    local DUI, ns = W.fresh()
    if live then live(ns.mod.db, ns) end
    ns.Profiles.Copy(W.id(ns, "Default"), "Look")
    change(select(2, W.id(ns, "Look")).settings, ns)
    DUI, ns = W.use(DUI, ns, "Look")
    return ns, DUI
end

T.test("profiles look: a setting that moves, resizes, shows or hides something stays the player's", function()
    local stays = {
        player = { ["amount.x"] = 34, ["cast.instant"] = true, ["auras.debuffBoss"] = true, ["auras.debuffMaxTime"] = 30,
            ["swing.showIcon"] = false, ["swingMain.showIcon"] = false, ["rail.height"] = 0, rowSplit = 40, ["border.size"] = 6, w = 99 },
        target = { rowSplit = 40, ["rank.x"] = 9 },
        party = { fillFrom = "left", ["percent.x"] = 20, width = 140 },
        raid10 = { stripHeight = 0, height = 40 },
        threat = { rowHeight = 30, dock = "free" },
    }
    local was = {}
    local ns = under(function(settings, before)
        for id, keys in pairs(stays) do
            settings.instances[id] = settings.instances[id] or {}
            was[id] = {}
            local live = before.mod.db.instances[id] or {}
            for k, v in pairs(keys) do was[id][k], settings.instances[id][k] = { rawget(live, k) }, v end
        end
        settings.minimap.size, settings.combo.hatch, settings.portraits.playerX = 111, false, 50
    end)
    for id, keys in pairs(stays) do
        for k in pairs(keys) do T.eq(rawget(ns.mod.db.instances[id] or {}, k), was[id][k][1], id .. " " .. k) end
    end
    T.eq(ns.mod.db.minimap.size, ns.DEFAULTS.minimap.size)
    T.eq(ns.mod.db.combo.hatch, ns.DEFAULTS.combo.hatch)
    T.eq(ns.mod.db.portraits.playerX, ns.DEFAULTS.portraits.playerX)
    errors()
end)

T.test("profiles look: colors and their sources, textures, fonts and text shadows come", function()
    local comes = {
        player = { ["health.source"] = "custom", ["health.custom"] = { 0.1, 0.2, 0.3 }, ["track.texture"] = "Smooth", ["name.font"] = "AsapCondensed500",
            ["name.outline"] = "OUTLINE", ["name.shadow"] = true, ["name.shadowX"] = 3 },
        party = { ["fill.source"] = "custom", ["fill.from"] = { 0.1, 0.2, 0.3 } },
        meter_main = { barColor = "custom", barCustom = { 0.4, 0.2, 0.1 }, numberFont = "AsapCondensed600" },
        general = { font = "AsapCondensed500" },
    }
    local ns = under(function(settings)
        for id, keys in pairs(comes) do
            settings.instances[id] = settings.instances[id] or {}
            for k, v in pairs(keys) do settings.instances[id][k] = v end
        end
        settings.plates.other = { nameColor = { 0.1, 0.1, 0.1 }, nameSize = 30 }
        settings.windows.bodyColor = { 0.2, 0.1, 0.1 }
    end)
    for id, keys in pairs(comes) do
        for k, v in pairs(keys) do T.eq(W.text(ns.mod.db.instances[id][k]), W.text(v), id .. " " .. k) end
    end
    T.eq(W.text(ns.mod.db.plates.other), W.text({ nameColor = { 0.1, 0.1, 0.1 } }))
    T.eq(ns.mod.db.windows.bodyColor[1], 0.2)
    errors()
end)

T.test("profiles look: what shows a piece, or brings another opacity, stays the player's", function()
    local ns = under(function(settings)
        settings.minimap.shadowAlpha, settings.minimap.textAlpha = 0, 0.6
        settings.plates.other = { body = "C", threatLook = "all", ghostStyle = "fade", questSource = "daylight" }
        settings.buffs.edgeSource = "category"
        settings.instances.player["predict.source"], settings.instances.player["ghost.style"] = "daylight", "fade"
        settings.instances.targettarget["name.alpha"] = nil
        settings.instances.general = { ["unit.texture"] = "smooth" }
    end, function(db)
        db.minimap.textAlpha, db.plates.other = 0, { body = "D", questSource = "custom", questAlpha = 0 }
        db.actionbars.panelAlpha = 0
        db.buffs.edgeSource, db.buffs.edgeAlpha = "custom", 0
        local player, tot = db.instances.player, db.instances.targettarget
        player.architecture, player["predict.source"], player["predict.absorbsAlpha"] = "porcelain", "custom", 0
        tot["name.alpha"], tot["rail.name.alpha"] = 0, 0.75
    end)
    local db = ns.mod.db
    T.eq(db.minimap.shadowAlpha, ns.DEFAULTS.minimap.shadowAlpha)
    T.eq(db.minimap.textAlpha, 0)
    T.eq(W.text(db.plates.other), W.text({ body = "D", questSource = "custom", questAlpha = 0 }))
    T.eq(db.actionbars.panelAlpha, 0)
    T.eq(db.buffs.edgeSource .. db.buffs.edgeAlpha, "custom0")
    local player, tot = db.instances.player, db.instances.targettarget
    T.eq(player["predict.source"] .. player["predict.absorbsAlpha"], "custom0")
    T.isnil(rawget(player, "ghost.style"))
    T.isnil((db.instances.general or {})["unit.texture"])
    T.eq(tot["name.alpha"], 0)
    T.eq(tot["rail.name.alpha"], 0.75)
    errors()
end)

-- A profile can come in with a stranger's Daylight UI profile (review 5, 39).
T.test("profiles look: a value of the wrong kind is not taken, and what was there stays", function()
    local color, of = { 1, 0, 0 }, { player = {}, meter_main = {}, xp = {} }
    local ns = under(function(settings)
        for _, key in ipairs({ "enabled", "swipe", "outline", "stacksSize", "unknown", "unknownColor" }) do settings.buffs[key] = color end
        settings.enabled, settings.raid.enabled = color, color
        settings.buffs.shadowColor, settings.buffs.stacksColor = "red", { 0, 0 / 0, 0 }
        settings.actionbars.panelColor, settings.portraits.collection = true, "Nobody"
        local I = settings.instances
        I.player["name.font"], I.player["name.shadow"], I.player["health.material"] = color, "yes", 5
        I.player["health.source"], I.player["cast.on"], I.player["border.color"] = "no such choice", color, { 2, 0, 0 }
        I.meter_main.barStops, I.meter_main.font = { count = 3, colors = { color, color } }, 7
        I.xp.font, I.xp.customColor = false, 1
        I.player.globalFollow = { ["missing.color"] = "yes" }
    end, function(db)
        db.actionbars.panelColor = { 0.5, 0.5, 0.5 }
        for id, was in pairs(of) do for k, v in pairs(db.instances[id]) do was[k] = W.deep(v) end end
    end)
    local db = ns.mod.db
    for key, d in pairs(ns.DEFAULTS.buffs) do if key ~= "enabled" then T.eq(W.text(db.buffs[key]), W.text(d), key) end end
    T.eq(db.buffs.enabled, true)
    T.isnil(db.buffs.unknown)
    T.isnil(db.buffs.unknownColor)
    T.eq(db.enabled, true)
    T.eq(db.raid.enabled, true)
    T.eq(db.actionbars.panelColor[1], 0.5)
    T.eq(db.portraits.collection, ns.DEFAULTS.portraits.collection)
    for id, was in pairs(of) do T.eq(table.concat(W.changes(was, db.instances[id]), "\n"), "", id) end
    errors()
end)

T.test("profiles look: an optional color or font and a gradient's stops come, three numbers a color", function()
    local stops = { count = 2, colors = { { 1, 0, 0 }, { 0, 0, 1 } } }
    local ns = under(function(settings)
        settings.actionbars.panelColor = { 0.1, 0.2, 0.3, 0 }
        settings.instances.xp.customColor = { 0.3, 0.2, 0.1 }
        settings.instances.chat.unreadFont = "Pinline450"
        settings.instances.meter_main.barColor, settings.instances.meter_main.barStops = "gradient", stops
        settings.portraits.collection = "Halftone"
    end)
    T.eq(W.text(ns.mod.db.actionbars.panelColor), W.text({ 0.1, 0.2, 0.3 }))
    T.eq(ns.mod.db.instances.xp.customColor[1], 0.3)
    T.eq(ns.mod.db.instances.chat.unreadFont, "Pinline450")
    T.eq(W.text(ns.mod.db.instances.meter_main.barStops), W.text(stops))
    T.eq(ns.mod.db.portraits.collection, "Halftone")
    errors()
end)

T.test("profiles look: a module never used here takes the profile's settings whole, and stays off", function()
    local ns = under(function(settings) settings.instances.pet.w = 77 end, function(db)
        db.pet.enabled = false
    end)
    T.eq(ns.IsOn("pet.enabled"), false)
    T.truthy(ns.mod.db.instances.pet.w ~= 77, "used here: its width stays")

    local DUI
    DUI, ns = W.fresh()
    ns.Profiles.Copy(W.id(ns, "Default"), "Look")
    select(2, W.id(ns, "Look")).settings.instances.pet.w = 77
    ns.Daylight.SetOwn("pet.enabled", false)
    ns.mod.db.instances.pet = nil
    DUI, ns = W.use(DUI, ns, "Look")
    T.eq(ns.IsOn("pet.enabled"), false)
    T.eq(ns.mod.db.instances.pet.w, 77)
    errors()
end)
