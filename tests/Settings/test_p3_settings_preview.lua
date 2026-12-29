local stub = require("stub")

-- The Settings Preview's inputs in the preview column (docs/tasks/p3-settings-preview.yaml,
-- p3-preview-c1.yaml; 059-J preview, previewControls, Hit and Heal): the scene, the fixture's
-- class, its health state, Hit and Heal, the note, the card, and the Global appearance
-- specimens. No input writes a store or redraws a live frame, and none outlives the window or a
-- reload.

local function player()
    return { name = "Pinno", class = "DRUID", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, mana = 300,
        maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        if o.saved then _G.DaylightUIDB = o.saved end
        stub.SetUnits({ player = player() })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    ns.mod.db.player.enabled = true
    ns.mod.db.target = ns.mod.db.target or {}
    ns.mod.db.target.enabled = true
    ns.Player.Apply()
    ns.Player.Target.Apply()
    return DUI, ns
end

local function plain(v)
    if type(v) ~= "table" then return v end
    local c = {}
    for k, x in next, v do c[k] = plain(x) end
    return c
end

local function dump(v)
    if type(v) ~= "table" then return type(v) == "number" and ("%.6f"):format(v) or tostring(v) end
    local keys = {}
    for k in next, v do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local out = {}
    for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. dump(v[k]) end
    return "{" .. table.concat(out, ",") .. "}"
end

local function openTab(ns, module, tab)
    ns.Workspace.Open(module)
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(tab or 1)
    return ns.Workspace.Window()
end

local function click(b) b:GetScript("OnClick")(b) end

-- The column's inputs by name, and what shows.
local function band(ns) return ns.Workspace.Window().inputs end
local function shown(c) return c.frame:IsShown() end

local function preview(ns) return ns.WorkspacePlayer.Preview() end
local function percentText(p) return stub.Text(p.Frame().text.percent) end

-- == The column ==

T.test("p3 preview: the Player page shows Scene, Class, Health, Hit and Heal with the note", function()
    local _, ns = load()
    local win = openTab(ns, "player", 1)
    local b = band(ns)
    T.truthy(b and b.frame:IsVisible(), "the column's inputs")
    T.truthy(shown(b.scene) and shown(b.class) and shown(b.health) and shown(b.hit) and shown(b.heal), "every input")
    T.eq(b.title:GetText(), "Live preview")
    T.eq(b.note:GetText(), "A sample, never faded. Weapon icons stand in. No spell lists, druid bars or moved parts.")
    T.eq(b.scene.value:GetText(), "Mid")
    T.eq(b.classLabel:GetText(), "Class")
    T.eq(b.heading.heading:GetText(), "Preview fixture")
    T.eq(b.hit.text:GetText(), "Hit")
    T.eq(b.heal.text:GetText(), "Heal")

    -- Top to bottom in the column: the head, the world, the note, the states, the card.
    local u = ns.Geometry.Px(win.column, 1)
    local function top(f) return -select(5, f:GetPoint(1)) / u end
    T.truthy(top(b.scene.frame) < top(win.specimen), "Scene above the world")
    T.truthy(top(win.specimen) + win.specH <= top(b.health.frame), "the states under the world")
    T.truthy(top(b.health.frame) < top(b.heading.frame), "the card under the states")
    T.eq(select(2, win.specimen:GetPoint(1)), win.column, "the world hangs in the column")
    ns.Workspace.Close()
end)

T.test("p3 preview: the Target starts as an NPC; Typography shows Scene only; every other page has the scene and card", function()
    local _, ns = load()
    openTab(ns, "target", 1)
    local b = band(ns)
    T.truthy(shown(b.scene) and shown(b.health) and shown(b.hit) and shown(b.heal), "scene and states")
    T.falsy(shown(b.class), "a ranked NPC has no class")
    T.truthy(shown(b.type) and shown(b.reaction) and shown(b.rank), "its type, reaction and rank")
    T.eq(b.heading.heading:GetText(), "Preview fixture")
    openTab(ns, "general", 1)
    T.truthy(shown(b.scene), "scene")
    T.falsy(shown(b.class) or shown(b.type) or shown(b.reaction) or shown(b.rank) or shown(b.health) or shown(b.hit),
        "no unit inputs on Typography")
    T.eq(b.note:GetText(), "Shared appearance sample. Local overrides remain independent.")
    T.eq(b.heading.heading:GetText(), "Native behavior")
    T.eq(b.desc:GetText(), "This material preview does not modify Daylight settings.")
    openTab(ns, "general", 2)
    T.truthy(shown(b.class) and shown(b.health) and shown(b.hit), "unit inputs on Unit frames")
    T.eq(b.note:GetText(), "Shared health material.")
    openTab(ns, "general", 3)
    T.falsy(shown(b.class) or shown(b.health) or shown(b.hit), "no unit inputs on Cast bars")
    T.eq(b.note:GetText(), "One bar for each state. A cast bar's own settings remain its own.")
    openTab(ns, "general", 4)
    T.falsy(shown(b.class) or shown(b.health) or shown(b.hit), "no unit inputs on Panels")
    T.eq(b.note:GetText(), "A meter and an experience bar with no settings of their own.")
    openTab(ns, "actionbars", 1)
    T.truthy(shown(b.scene), "Action bars keeps the scene")
    T.eq(b.note:GetText(), "Off: changes apply when you turn it on.", "its own switch is off")
    openTab(ns, "windows", 1)
    T.truthy(shown(b.scene), "a page with no preview keeps the scene")
    openTab(ns, "meters", 1)
    T.truthy(shown(b.scene) and not shown(b.health), "the meters page: scene, no states")
    T.eq(b.note:GetText(), "Live sample. Native layout and behavior are not simulated.")
    local win = ns.Workspace.Window()
    T.truthy(win.specimenView.jk.scene1 and win.specimenView.jk.scene1:IsShown(), "the scene behind the meter")
    ns.Workspace.Close()
end)

-- == Health ==

T.test("p3 preview: Health states, Hit and Heal move the preview's health in 20s, kept between 0 and 100", function()
    local _, ns = load()
    openTab(ns, "player", 1)
    local b, P = band(ns), ns.WorkspacePreview
    T.eq(percentText(preview(ns)), "74%", "Combat, 059-J's 74")
    ns.Controls.Set(b.health, "full")
    T.eq(percentText(preview(ns)), "100%")
    click(b.heal.hit)
    T.eq(P.Percent(), 100, "Heal stops at 100")
    ns.Controls.Set(b.health, "low")
    T.eq(percentText(preview(ns)), "25%")
    click(b.hit.hit)
    T.eq(percentText(preview(ns)), "5%")
    click(b.hit.hit)
    T.eq(P.Percent(), 0, "Hit stops at 0")
    T.eq(percentText(preview(ns)), "0%")
    click(b.heal.hit)
    T.eq(percentText(preview(ns)), "20%")

    -- The Target's preview takes the same state.
    openTab(ns, "target", 1)
    T.eq(stub.Text(ns.WorkspacePlayer.Target.Preview().Frame().text.percent), "20%")
    ns.Workspace.Close()
end)

T.test("p3 preview: Hit and Heal flash the preview frame as its own setting says", function()
    local _, ns = load()
    openTab(ns, "player", 1)
    local b = band(ns)
    local seen = {}
    local was = ns.Render.MaterialFlash
    ns.Render.MaterialFlash = function(m, kind, o)
        seen[#seen + 1] = { m = m, kind = kind }
        return was(m, kind, o)
    end
    click(b.hit.hit)
    click(b.heal.hit)
    ns.Render.MaterialFlash = was
    local m = preview(ns).Frame().health.material
    T.truthy(#seen >= 1, "a flash")
    for _, s in ipairs(seen) do T.truthy(s.m == m, "only on the preview's material") end
    T.eq(seen[1].kind, "hit")
    ns.Workspace.Close()

    -- Hit follows Damage flash, Heal follows Healing flash.
    local function strikes()
        openTab(ns, "player", 1)
        local got = {}
        ns.Render.MaterialFlash = function(m, kind, o) got[#got + 1] = kind; return was(m, kind, o) end
        click(band(ns).hit.hit)
        ns.Render.MaterialFlash(preview(ns).Frame().health.material, "none", {})
        click(band(ns).heal.hit)
        ns.Render.MaterialFlash = was
        ns.Workspace.Close()
        return table.concat(got, ",")
    end
    T.truthy(ns.Player.Set("border.damageFlash", false))
    T.eq(strikes(), "none,heal", "Damage flash off: Hit draws none, Heal still flashes")
    T.truthy(ns.Player.Set("border.damageFlash", true))
    T.truthy(ns.Player.Set("border.healFlash", false))
    T.eq(strikes(), "hit,none", "Healing flash off: Heal draws none, Hit still flashes")
    T.truthy(ns.Player.Set("border.damageFlash", false))
    T.eq(strikes(), "none", "both off: none")
end)

-- == Class ==

T.test("p3 preview: a picked class gives the preview its class, portrait and resource; Your class the player's", function()
    local _, ns = load()
    openTab(ns, "player", 1)
    local b, p = band(ns), preview(ns)
    T.eq(p.ClassToken(), "DRUID", "the player's own at first")
    ns.Controls.Set(b.class, "ROGUE")
    T.eq(p.ClassToken(), "ROGUE")
    T.eq(select(4, p.Resource()), "ENERGY", "a rogue's energy")
    T.eq(ns.Portrait.Token(p, ns.WorkspacePlayer.FIXTURE), "ROGUE", "the portrait's class")
    ns.Controls.Set(b.class, "SHAMAN")
    T.eq(p.ClassToken(), "SHAMAN")
    T.eq(select(4, p.Resource()), "MANA")
    ns.Controls.Set(b.class, "own")
    T.eq(p.ClassToken(), "DRUID")
    T.eq(ns.Portrait.Token(p, ns.WorkspacePlayer.FIXTURE), "DRUID", "the player's own portrait, as the live frame")
    ns.Workspace.Close()
end)

-- == Scene ==

T.test("p3 preview: the scene draws 059-J's backdrop behind the preview", function()
    local _, ns = load()
    openTab(ns, "player", 1)
    local win, b = ns.Workspace.Window(), band(ns)
    local jk = win.specimenView.jk
    T.truthy(jk.scene1 and jk.scene1:IsShown() and jk.light and jk.light:IsShown(), "Mid: its backdrop and its light")
    local rim = win.worldView.jk
    T.truthy(rim.linerimT and rim.linerimT:IsShown() and rim.rimTR and rim.rimTR:IsShown(), "the world's rounded 1 px rim")
    T.truthy(win.worldFrame:GetFrameLevel() > win.specimen:GetFrameLevel(), "over the preview")
    ns.Controls.Set(b.scene, "bright")
    T.eq(ns.WorkspacePreview.Scene(), "bright")
    T.truthy(jk.scene1:IsShown(), "the backdrop")
    T.falsy(jk.light and jk.light:IsShown(), "no light on Bright")
    ns.Workspace.Close()
end)

-- == Isolation ==

T.test("p3 preview: no preview input writes a store or touches the live Player", function()
    local _, ns = load()
    openTab(ns, "player", 1)
    local b = band(ns)
    local saved = dump(plain(_G.DaylightUIDB))
    local live = ns.Player.Production
    local calls = {}
    local kept = {}
    for _, name in ipairs({ "Refresh", "Layout", "Apply", "Colors", "Health", "Power", "Flash", "Texts", "Name" }) do
        kept[name] = live[name]
        live[name] = function(...)
            calls[#calls + 1] = name
            return kept[name](...)
        end
    end
    local f = ns.Player.Frame()
    local value = f.health:GetValue()

    for _, s in ipairs({ "dark", "bright", "mid" }) do ns.Controls.Set(b.scene, s) end
    for _, c in ipairs({ "ROGUE", "WARRIOR", "MAGE", "own" }) do ns.Controls.Set(b.class, c) end
    for _, h in ipairs({ "full", "low", "combat" }) do ns.Controls.Set(b.health, h) end
    click(b.hit.hit)
    click(b.heal.hit)
    T.eq(dump(plain(_G.DaylightUIDB)), saved, "no store written on the Player page")

    -- Opening another page saves the page; its inputs write nothing more.
    openTab(ns, "general", 2)
    saved = dump(plain(_G.DaylightUIDB))
    ns.Controls.Set(b.class, "PALADIN")
    ns.Controls.Set(b.scene, "dark")
    click(b.hit.hit)
    click(b.heal.hit)

    for name, fn in pairs(kept) do live[name] = fn end
    T.eq(#calls, 0, "the live Player: " .. table.concat(calls, ", "))
    T.eq(f.health:GetValue(), value, "the live health")
    T.eq(dump(plain(_G.DaylightUIDB)), saved, "no store written")
    ns.Workspace.Close()
end)

T.test("p3 preview: inputs start over when Settings closes and after a reload", function()
    local _, ns = load()
    openTab(ns, "player", 1)
    local b, P = band(ns), ns.WorkspacePreview
    ns.Controls.Set(b.scene, "dark")
    ns.Controls.Set(b.class, "WARLOCK")
    ns.Controls.Set(b.health, "low")
    click(b.hit.hit)
    ns.Workspace.Close()
    T.eq(P.Scene(), "mid")
    T.eq(P.Class(), "own")
    T.eq(P.Health(), "combat")
    T.eq(P.Percent(), 74)
    openTab(ns, "player", 1)
    T.eq(percentText(preview(ns)), "74%", "drawn at Combat again")
    T.eq(preview(ns).ClassToken(), "DRUID", "the player's class again")
    T.eq(band(ns).class.value:GetText(), "Your class")

    ns.Controls.Set(band(ns).health, "full")
    stub.FireEvent("PLAYER_LOGOUT")
    local _, again = load({ saved = plain(_G.DaylightUIDB) })
    T.eq(again.WorkspacePreview.Percent(), 74, "a reload starts at Combat")
    T.eq(again.WorkspacePreview.Class(), "own")
    openTab(again, "player", 1)
    T.eq(percentText(again.WorkspacePlayer.Preview()), "74%")
    again.Workspace.Close()
end)

-- == Global appearance ==

T.test("p3 preview: Typography draws the General fonts; a font pick redraws it", function()
    local _, ns = load()
    local win = openTab(ns, "general", 1)
    local P = ns.WorkspacePreview
    local spec = win.specH
    T.truthy(spec >= P.TypographyPx(ns.Layout.Scale(win.p.frame)), "the world fits the sample")
    local seen = {}
    local was = ns.Render.Font
    ns.Render.Font = function(fs, key, px, style)
        seen[#seen + 1] = key
        return was(fs, key, px, style)
    end
    ns.Workspace.Layout()
    ns.Render.Font = was
    local general, numbers = false, false
    for _, k in ipairs(seen) do
        if k == ns.Media.GENERAL then general = true end
        if k == ns.Media.GENERAL_NUMBERS then numbers = true end
    end
    T.truthy(general and numbers, "the General font and numbers font")
    ns.Workspace.Close()
end)

T.test("p3 preview: Unit frames shows the global look on a store of its own, never the player's", function()
    local _, ns = load()
    T.truthy(ns.Player.Set("bloom.alpha", 0.9), "a local value on the player")
    T.truthy(ns.Links.SetGlobal("unit.bloom", 0.3))
    ns.Workspace.GeneralChanged()
    local saved = dump(plain(_G.DaylightUIDB))
    openTab(ns, "general", 2)
    local sample = ns.WorkspacePreview.Sample()
    T.truthy(sample and sample.Frame(), "a sample frame")
    T.truthy(sample ~= ns.WorkspacePlayer.Preview(), "its own instance")
    T.near(sample.Settings()["bloom.alpha"], 0.3, 1e-9, "the global value, not the player's local one")
    T.falsy(sample.Frame().frame:IsProtected(), "no secure button")
    T.falsy(sample.Frame().events:IsEventRegistered("UNIT_HEALTH"), "no unit events")
    T.eq(stub.Text(sample.Frame().text.percent), "74%")
    ns.Workspace.Close()
    T.eq(dump(plain(_G.DaylightUIDB)), saved, "opening it wrote nothing")
end)
