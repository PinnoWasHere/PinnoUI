local stub = require("stub")

-- Every bar PenUltimate UI draws takes a bar texture (D23, docs/tasks/shared-media-names.yaml): the pick reaches the bar's fill at
-- once, its reset gives the flat fill back, and the page offers PenUltimate UI's textures.

local function file(t) return t:GetTexture() end

-- What bars() gives wears the pick once set(key) stores it, and is flat before it and after the reset.
local function wears(M, name, bars, set)
    local function all(want, when)
        local list = bars()
        T.truthy(#list > 0, name .. ": bars to look at")
        for i, t in ipairs(list) do T.eq(file(t), want, name .. " piece " .. i .. " " .. when) end
    end
    all(M.WHITE, "before")
    set("Glass")
    all(M.Bars.Glass, "with Comic Glass")
    set("lsm:Pinline.Inlay")
    all(M.Bars.Inlay, "with an old name")
    set(nil)
    all(M.WHITE, "after the reset")
end

-- The control label in section tab (its shown name) of module page, in the open settings window.
local function control(ns, page, tab, label)
    local WS, found = ns.Workspace, nil
    WS.Open(page)
    local win = WS.Window()
    for _, b in ipairs(T.sections(win)) do
        if b.text:GetText() == tab then
            b:GetScript("OnClick")(b)
            for _, row in ipairs(win.page.rows) do
                for _, c in ipairs(row.controls or {}) do if c and c.o.label == label then found = c end end
            end
        end
    end
    WS.Close()
    return found
end

local function offers(ns, page, tab, label)
    local c = control(ns, page, tab, label)
    T.truthy(c, page .. " / " .. tab .. ": " .. label)
    local names = {}
    for _, ch in ipairs(c and c.o.choices() or {}) do names[ch[2]] = ch[3] or true end
    T.eq(names["Comic Relief"], ns.Media.Bars.SoftRelief, page .. " / " .. tab .. ": offers Soft Relief over its texture")
    return c
end

local function solo(class, token, powerType)
    return stub.LoadPlugin({ module = true, before = function()
        stub.SetScreen(5120, 1440, 0.64)
        stub.SetUnits({ player = { name = "Pinno", class = class or "WARRIOR", isPlayer = true, health = 620, maxHealth = 1000, pct = 62,
            power = 50, maxPower = 100, mana = 300, maxMana = 500, powerType = powerType or 1, powerToken = token or "RAGE",
            guid = "Player-1-0000TEST", level = 60 } })
    end })
end

T.test("bar textures: the player's health and power, their stops and the page", function()
    local _, ns = solo()
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    local P, f, M = ns.Player, ns.Player.Frame(), ns.Media
    local function pieces(bar) return function() return { bar:GetStatusBarTexture(), bar.material.lo, bar.material.hi } end end
    wears(M, "health", pieces(f.health), function(v) if v then P.Set("fill.texture", v) else P.Reset("fill.texture") end end)
    wears(M, "power", pieces(f.power), function(v) if v then P.Set("power.fill.texture", v) else P.Reset("power.fill.texture") end end)
    P.Set("health.mode", "both")
    P.Set("fill.texture", "Embedded")
    T.eq(file(f.health.material.lo), M.Bars.Embedded, "Both's pieces wear it")
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)

T.test("bar textures: the joined swing timer", function()
    local _, ns = solo()
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    stub.FireEvent("PLAYER_SWING", 2.6, Enum.PlayerSwingType.MainHand)
    local lane = ns.Player.Production.swing.lanes.main
    wears(ns.Media, "swing", function() return { lane.b.bar.lane.piece } end,
        function(v) if v then ns.Player.Set("swingPigment.texture", v) else ns.Player.Reset("swingPigment.texture") end end)
end)

T.test("bar textures: party health, power and cast, a saved pick kept as saved", function()
    local W = require("party_world")
    local _, ns = W.Load()
    local P, M = ns.Party, ns.Media
    local function bar(name)
        return function()
            local out = {}
            for i = 1, 2 do out[i] = P.Tile(i).Frame()[name]:GetStatusBarTexture() end
            return out
        end
    end
    wears(M, "party health", bar("health"), function(v) P.Set("fill.texture", v) end)
    wears(M, "party power", bar("power"), function(v) P.Set("strip.fill.texture", v) end)
    P.Set("fill.texture", "lsm:Pinline.Glass")
    T.eq(rawget(ns.Layout.Peek("party"), "fill.texture"), "lsm:Pinline.Glass")
    offers(ns, "party", "Health", "Bar texture")
    offers(ns, "party", "Power", "Power bar texture")
    offers(ns, "party", "Cast", "Cast bar texture")
    W.Clean()
end)

T.test("bar textures: raid health and power", function()
    local W = require("raid_world")
    local _, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    local function bar(name) return function() return { R.Tile(1).Frame()[name]:GetStatusBarTexture() } end end
    wears(ns.Media, "raid health", bar("health"), function(v) R.Set("fill.texture", v, 10) end)
    wears(ns.Media, "raid power", bar("power"), function(v) R.Set("strip.fill.texture", v, 10) end)
    offers(ns, "raid", "Health", "Bar texture")
    offers(ns, "raid", "Power", "Power bar texture")
end)

T.test("bar textures: a nameplate's face", function()
    local W = require("plates_world")
    local _, ns = W.load({ units = { nameplate1 = W.mob("Wolf") } })
    local p = W.show("nameplate1")
    local s = ns.Plates.States()[p]
    wears(ns.Media, "plate", function() return { s.tex.face, s.tex.tap } end, function(v)
        ns.mod.db.plates.faceTexture = v or "Flat"
        ns.Plates.Apply()
        stub.RunTimers()
    end)
    offers(ns, "plates", "Body", "Bar texture")
end)

T.test("bar textures: the cast's strip values and the experience bar's lanes in both looks", function()
    local _, ns = solo()
    local PT, X, M = ns.PlayerTiming, ns.XPBar, ns.Media
    local s = ns.Layout.Fill({ ["castFace.texture"] = "Glass" }, ns.Player.DEFAULTS, ns.Player.FOLLOW)
    T.eq(PT.IvoryValues(s, PT.IvoryState(s, "normal"), 200, 14, 1).texture, "Glass")
    for _, look in ipairs({ "current", "classic" }) do
        for _, pick in ipairs({ "Flat", "Glass" }) do
            local o = X.DrawList(400, 20, { e = 500, r = 100, q = 100, max = 1000, level = 5, known = true }, X.Palette(X.Colors(nil, X.DEFAULTS), X.DEFAULTS),
                { look = look, lanes = "full", barTexture = pick, trackAlpha = 1 }, 1)
            local worn = {}
            for _, it in ipairs(o) do
                if it.key:find("earned") or it.key == "xp:rested" or it.key == "xp:banked" then worn[#worn + 1] = it.file end
            end
            T.truthy(#worn >= 3)
            for _, f in ipairs(worn) do T.eq(f, pick == "Flat" and M.WHITE or M.Bars.Glass, look .. " " .. pick) end
        end
    end
    offers(ns, "xp", "Appearance", "Bar texture")
end)

T.test("bar textures: a banner's bar", function()
    local w = require("banner_world").load()
    w:show("quest")
    wears(w.ns.Media, "banner", function() return { w:part("quest").shapes.Card.card.part } end, function(v) w:set("questBarTexture", v or "Flat") end)
    offers(w.ns, "banners", "Quest progress", "Bar texture")
    offers(w.ns, "banners", "Reputation", "Bar texture")
end)

T.test("bar textures: the druid form bars, and the predicted part Daylight UI colors flat", function()
    local DUI, ns, UF = stub.LoadPlugin({ module = true, before = function()
        stub.SetScreen(2560, 1440, 0.64)
        stub.units.player = { name = "Leafy", isPlayer = true, class = "DRUID", powerType = 0, powerToken = "MANA", mana = 800, maxMana = 1000,
            power = 0, maxPower = 100 }
        stub.knownSpells[5487], stub.knownSpells[768] = true, true
    end })
    stub.RunTimers()
    DUI:Set("UnitFrames", "druid.enabled", true)
    DUI:Set("UnitFrames", "druid.layout", "over")
    ns.mod.db.druidBars.enabled = true
    local function set(v)
        ns.mod.db.druidBars.fillTexture = v or "Flat"
        ns.Druid.Apply()
        stub.RunTimers()
    end
    set("Flat")
    local gains = {}
    wears(ns.Media, "druid", function()
        local out = {}
        for r, c in pairs(ns.Druid.Cells()) do
            out[#out + 1] = c.bar.face
            if c.gain then gains[r.sgain] = true end
        end
        return out
    end, set)
    T.truthy(next(gains), "a row with a predicted part")
    set("Glass")
    for t in pairs(gains) do T.eq(file(t), ns.Media.Bars.Glass, "the predicted part wears it too") end
    ns.mod.db.druidBars.enabled = false
    ns.Druid.Apply()
    for t in pairs(gains) do
        local r, g, b = t:GetVertexColor()
        T.eq(("%d %d %d"):format(r, g, b), "1 1 1", "given back with no tint of ours")
    end
    T.eq(#UF.DruidBars.Rows() > 0, true)
end)

T.test("bar textures: Material C keeps its middle stop under every texture, each half on its band of the file", function()
    local _, ns = solo()
    local X, M = ns.XPBar, ns.Media
    local view = ns.Render.NewView(CreateFrame("Frame", nil, UIParent), { id = "xp" })
    for _, case in ipairs({ { "Flat", M.WHITE }, { "Missing", M.WHITE }, { "lsm:Nobody's", M.WHITE }, { "Glass", M.Bars.Glass } }) do
        local list = X.DrawList(400, 100, { e = 500, r = 100, q = 100, max = 1000, level = 5, known = true },
            X.Palette(X.Colors(nil, X.DEFAULTS), X.DEFAULTS), { look = "classic", lanes = "full", barTexture = case[1], trackAlpha = 1 }, 1)
        ns.Render.Execute(view, list)
        ns.Render.Bands(view, list)
        local top, low = view.jk["xp:earnedTop"], view.jk["xp:earnedBottom"]
        T.eq(file(top), case[2], case[1])
        T.eq(top:GetHeight(), low:GetHeight() * 32 / 68, case[1] .. ": the stop at 32%")
        T.eq(table.concat({ top:GetTexCoord() }, " "), "0 1 0 0.32", case[1])
        T.eq(table.concat({ low:GetTexCoord() }, " "), "0 1 0.32 1", case[1])
    end
end)

T.test("bar textures: a druid's nested mana wears the strip it is in, never the other look's pick", function()
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetScreen(2560, 1440, 0.64)
        stub.units.player = { name = "Leafy", isPlayer = true, class = "DRUID", powerType = 1, powerToken = "RAGE", mana = 800, maxMana = 1000,
            power = 40, maxPower = 100 }
    end })
    DUI:Set("UnitFrames", "druid.enabled", false)
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    stub.RunTimers()
    local P, M, f = ns.Player, ns.Media, ns.Player.Frame()
    T.truthy(f.mana:IsShown(), "fixture: the nested mana")
    local function mana() return file(f.mana.onFill.stopsTop) end
    P.Set("power.look", "porcelain")
    P.Set("power.texture", "Glass")
    T.eq(mana(), M.Bars.Glass, "Porcelain power")
    P.Set("power.look", "E")
    T.eq(mana(), M.WHITE, "the other look's own, flat")
    P.Set("power.fill.texture", "Inlay")
    T.eq(mana(), M.Bars.Inlay)
    P.Reset("power.fill.texture")
    T.eq(mana(), M.WHITE)
end)

T.test("bar textures: focus, pet and target of target power, from their own pages", function()
    local W, TW = require("secondary_world"), require("tot_world")
    for _, name in ipairs({ "focus", "pet", "targettarget" }) do
        local _, ns
        if name == "targettarget" then _, ns = TW.load({ on = true, target = TW.mob({}), tot = TW.ally({}) })
        else _, ns = W.load({ on = name, focus = W.mob({}), pet = W.beast() }) end
        local inst = name == "focus" and ns.Player.Focus or name == "pet" and ns.Player.Pet or ns.Player.TargetTarget
        inst.Set("showPower", true)
        local c = offers(ns, name, "Power", "Power bar texture")
        wears(ns.Media, name .. " power", function() return { inst.Frame().power:GetStatusBarTexture() } end,
            function(v) if v then c.o.set(v) else c.o.reset.run() end end)
        T.truthy(c.o.reset.isDefault())
    end
end)
