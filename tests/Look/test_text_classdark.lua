local stub = require("stub")

-- Class (dark) text (docs/tasks/text-classdark.yaml): a third text color beside Solid and
-- Gradient, the end of the unit's fill pair scaled toward black by its darkness. A choice for the
-- texts on the fill (Player and Target amount and percent, the target of target's name and
-- percent, Party's percent, Raid's name and percent), which are Solid by default. It splits at
-- the fill edge and draws the Solid color past it (test_text_split).
-- Porcelain and the player's own choices keep theirs.

local function player(o)
    o = o or {}
    return { name = "Pinno", class = o.class or "ROGUE", isPlayer = true, health = 3900, maxHealth = 3900,
        pct = o.pct or 100, mana = 100, maxMana = 100, powerType = 3, powerToken = "ENERGY",
        guid = "Player-1-0000TEST", level = 60 }
end

-- The Player, its amount and percent set to Class (dark) unless o.plain.
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player(o) })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    if not o.plain then
        for _, t in ipairs({ "amount", "percent" }) do ns.Player.Set(t .. ".source", "classdark") end
    end
    if o.set then
        for k, v in pairs(o.set) do ns.Player.Set(k, v) end
    end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    return DUI, ns
end

local function near3(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for i = 1, 3 do if math.abs(stub.Plain(a[i]) - b[i]) > 1e-6 then return false end end
    return true
end

local function ink(fs) return { fs:GetTextColor() } end

-- WCAG 2 contrast of two colors.
local function lum(c)
    local function lin(x) return x <= 0.04045 and x / 12.92 or ((x + 0.055) / 1.055) ^ 2.4 end
    return 0.2126 * lin(c[1]) + 0.7152 * lin(c[2]) + 0.0722 * lin(c[3])
end
local function contrast(a, b)
    local x, y = lum(a), lum(b)
    return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05)
end

local function darkOf(S, c) return S.DarkInk(c, S.TEXT_DARK.darkness) end

-- The shadow a font string casts: its offset in physical px and its color.
local function cast(ns, fs)
    local off, c = fs.__shadowOffset or { 0, 0 }, fs.__shadowColor or { 0, 0, 0, 0 }
    local px = ns.Geometry.Px(fs, 1)
    return { x = off[1] / px, y = off[2] / px, r = c[1], g = c[2], b = c[3], a = c[4] }
end
-- The shadow as switched on, by set(key, value) of the text named name.
local function isBlack(ns, fs, what, set, name)
    if set then T.truthy(set(name .. ".shadow", true)) end
    local s = cast(ns, fs)
    T.eq(s.r + s.g + s.b, 0, what .. ": black")
    T.near(s.a, 0.9, 1e-6, what .. ": at 90%")
end

-- == The measured darkness ==

T.test("classdark: the default darkness reaches 4.5:1 on both ends of every pair black can, and the cream reads on the well", function()
    local _, ns = load()
    local S = ns.Style
    local pairs_ = {}
    for k, p in pairs(S.M028.classes) do pairs_[k] = p end
    for k, p in pairs(S.COMIC.reactions) do pairs_[k] = p end
    pairs_.NONE = { S.NPC_NEUTRAL, S.NPC_NEUTRAL }
    local well = S.M028.well
    T.truthy(contrast(S.COMIC.white, well) >= 4.5 and contrast(S.COMIC.text, well) >= 4.5, "the Solid ink past the fill edge reads on the well")
    local below = {}
    for k, p in pairs(pairs_) do
        local t = darkOf(S, p[2])
        local reach = math.min(contrast({ 0, 0, 0 }, p[1]), contrast({ 0, 0, 0 }, p[2]))
        if reach >= 4.5 then
            T.truthy(contrast(t, p[1]) >= 4.5 and contrast(t, p[2]) >= 4.5, k .. ": 4.5:1 on both ends")
        else
            below[#below + 1] = k
        end
    end
    table.sort(below)
    T.eq(table.concat(below, " "), "DEATHKNIGHT DEMONHUNTER HOSTILE NONE SHAMAN WARLOCK", "the pairs black itself cannot reach 4.5:1 on")
    T.near(S.TEXT_DARK.darkness, 0.9, 1e-9, "the measured darkness")

    -- 0.89 leaves Friendly's end under 4.5:1: 0.9 is the least whole percent that reaches every reachable pair.

    local friendly = S.COMIC.reactions.FRIENDLY
    T.truthy(contrast(S.DarkInk(friendly[2], 0.89), friendly[2]) < 4.5, "0.89 is not enough")
end)

T.test("classdark: DarkInk scales toward black and holds darkness to 0..1", function()
    local _, ns = load()
    local S = ns.Style
    T.truthy(near3(S.DarkInk({ 1, 0.5, 0 }, 0.5), { 0.5, 0.25, 0 }), "half")
    T.truthy(near3(S.DarkInk({ 1, 0.5, 0 }, 2), { 0, 0, 0 }), "held at black")
    T.truthy(near3(S.DarkInk({ 1, 0.5, 0 }, -1), { 1, 0.5, 0 }), "held at the color")
    T.isnil(S.DarkInk(nil, 0.5), "no color")
end)

-- == Player ==

T.test("classdark: the Player's amount and percent are Solid by default and take Class (dark); the name keeps Solid", function()
    local _, bare = load({ plain = true })
    for _, t in ipairs({ "amount", "percent" }) do
        T.eq(bare.Player.Settings()[t .. ".source"], "neutral", t .. ": Solid by default")
        T.truthy(near3(ink(bare.Player.Frame().text[t]), bare.Player.SolidInk(t)), t .. ": in the Solid color")
    end

    local _, ns = load()
    local P, f, S = ns.Player, ns.Player.Frame(), ns.Style
    local want = darkOf(S, S.M028.classes.ROGUE[2])
    for _, name in ipairs({ "amount", "percent" }) do
        T.eq(P.Settings()[name .. ".source"], "classdark", name .. ": as chosen")
        T.truthy(near3(ink(f.text[name]), want), name .. ": the Rogue's end, darkened")
        T.falsy(ns.Render.TextGradientState(f.text[name]).on, name .. ": no gradient")
        isBlack(ns, f.text[name], name, P.Set, name)
    end
    T.eq(P.Settings()["name.source"], "neutral", "the name stays Solid")
    T.truthy(near3(ink(f.text.name), P.SolidInk("name")), "the name in the Solid color")
    isBlack(ns, f.text.name, "the name's shadow", P.Set, "name")
    T.eq(#stub.errors, 0)
end)

T.test("classdark: the ink follows the class, the health and the darkness setting, with reset", function()
    local _, ns = load({ class = "PRIEST" })
    local P, f, S = ns.Player, ns.Player.Frame(), ns.Style
    T.truthy(near3(ink(f.text.percent), darkOf(S, S.M028.classes.PRIEST[2])), "Priest")
    stub.units.player.pct, stub.units.player.health = 30, 1170
    stub.FireEvent("UNIT_HEALTH", "player")
    T.truthy(near3(ink(f.text.percent), darkOf(S, S.M028.classes.PRIEST[2])), "the same at 30%")
    T.truthy(P.Set("percent.dark", 0.5))
    T.truthy(near3(ink(f.text.percent), S.DarkInk(S.M028.classes.PRIEST[2], 0.5)), "darkness 0.5")
    T.truthy(near3(ink(f.text.amount), darkOf(S, S.M028.classes.PRIEST[2])), "the amount keeps its own")
    P.Set("percent.dark", 3)
    T.eq(P.Settings()["percent.dark"], 1, "held at its bound")
    P.Reset("percent.dark")
    T.near(P.Settings()["percent.dark"], S.TEXT_DARK.darkness, 1e-9, "reset")
    T.truthy(P.Set("health.source", "custom"))
    T.truthy(P.Set("health.custom2", { 0.8, 0.2, 0.4 }))
    T.truthy(near3(ink(f.text.percent), darkOf(S, { 0.8, 0.2, 0.4 })), "the player's own fill pair")
end)

T.test("classdark: a Dark fill or a hidden class takes the Solid color; nothing compares a secret", function()
    local _, ns = load()
    local P, f, S = ns.Player, ns.Player.Frame(), ns.Style
    T.truthy(P.Set("health.mode", "dark"))
    T.truthy(near3(ink(f.text.percent), P.SolidInk("percent")), "Dark fill: Solid")
    P.Reset("health.mode")
    stub.units.player.class = stub.Secret("ROGUE")
    P.Apply()
    T.truthy(near3(ink(f.text.percent), P.SolidInk("percent")), "hidden class: Solid on the Dark fill")
    T.eq(#stub.errors, 0)
end)

T.test("classdark: Porcelain keeps its sources and inks; a stored choice keeps its meaning", function()
    local _, ns = load({ plain = true, set = { architecture = "porcelain" } })
    local P, f = ns.Player, ns.Player.Frame()
    T.eq(P.Settings()["percent.source"], "neutral", "Porcelain's source")
    T.truthy(near3(ink(f.text.percent), ns.Style.PLAYER.cream), "Porcelain's cream")

    local _, ns2 = load({ set = { ["amount.source"] = "neutral", ["percent.source"] = "custom",
        ["percent.custom"] = { 0.1, 0.9, 0.1 } } })
    local f2 = ns2.Player.Frame()
    T.truthy(near3(ink(f2.text.amount), ns2.Player.SolidInk("amount")), "a stored Solid stays Solid")
    T.truthy(near3(ink(f2.text.percent), { 0.1, 0.9, 0.1 }), "a stored color stays")
    isBlack(ns2, f2.text.amount, "a Solid text keeps the black shadow", ns2.Player.Set, "amount")
end)

T.test("classdark: the Player page offers Class (dark) and its darkness, live only while chosen", function()
    local _, ns = load()
    ns.WorkspacePlayer.SelectText("percent")
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    local found = {}
    for _, b in ipairs(T.sections(win)) do
        b:GetScript("OnClick")(b)
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                local l = c and c.o and c.o.label
                if l == "Text color" or l == "Darkness" then found[l] = c end
            end
        end
        if found.Darkness then break end
    end
    local pick, slider = found["Text color"], found.Darkness
    T.truthy(pick and slider, "both controls")
    local labels = {}
    for _, c in ipairs(pick.o.choices()) do labels[#labels + 1] = c[2] end
    T.eq(table.concat(labels, ", "), "Solid color, Gradient, Class (dark)")
    T.eq(pick.o.get(), "classdark", "the percent shows Class (dark)")
    T.eq(slider.o.get(), 90, "the darkness as a percent")
    T.falsy(slider.o.disabled(), "live")
    slider.o.set(60)
    T.near(ns.Player.Settings()["percent.dark"], 0.6, 1e-9, "stored")
    pick.o.set("custom")
    T.eq(ns.Player.Settings()["percent.source"], "neutral", "Solid at its default")
    T.truthy(slider.o.disabled(), "the darkness rests under Solid")
    T.truthy(near3(ink(ns.Player.Frame().text.percent), ns.Player.SolidInk("percent")), "in the Solid color")
    pick.o.set("classdark")
    T.eq(ns.Player.Settings()["percent.source"], "classdark", "back")
    ns.Workspace.Close()
    T.eq(#stub.errors, 0)
end)

-- == Target and target of target ==

T.test("classdark: the Target's amount and percent take the reaction's end, darkened", function()
    local TW = require("target_world")
    local _, ns = TW.load({ target = TW.mob() })
    local f, S = ns.Player.Target.Frame(), ns.Style
    for _, t in ipairs({ "amount", "percent" }) do
        T.truthy(ns.Player.Target.Set(t .. ".source", "classdark"))
        T.truthy(near3(ink(f.text[t]), darkOf(S, S.COMIC.reactions.HOSTILE[2])), "hostile " .. t)
    end
    isBlack(ns, f.text.percent, "the Target's percent", ns.Player.Target.Set, "percent")
    T.eq(#stub.errors, 0)
end)

T.test("classdark: a secret or missing reaction takes the neutral gray's dark, comparing nothing", function()
    local TW = require("target_world")
    local _, ns = TW.load({ target = TW.mob({ reaction = stub.Secret(2) }) })
    local f, S = ns.Player.Target.Frame(), ns.Style
    T.truthy(ns.Player.Target.Set("percent.source", "classdark"))
    T.truthy(near3(ink(f.text.percent), darkOf(S, S.NPC_NEUTRAL)), "secret reaction")
    T.eq(#stub.errors, 0)
end)

T.test("classdark: the target of target's name and percent take it, and its page offers it", function()
    local TT = require("tot_world")
    local _, ns = TT.load({ tot = TT.ally() })
    local inst, S = ns.Player.TargetTarget, ns.Style
    for _, t in ipairs({ "name", "percent" }) do T.truthy(inst.Set(t .. ".source", "classdark")) end
    local f = inst.Frame()
    local want = darkOf(S, S.M028.classes.SHAMAN[2])
    T.truthy(near3(ink(f.text.name), want), "the name")
    T.truthy(near3(ink(f.text.percent), want), "the percent")
    isBlack(ns, f.text.name, "the name's shadow", inst.Set, "name")
    ns.Workspace.Open("targettarget")
    local win = ns.Workspace.Window()
    local found = {}
    for _, b in ipairs(T.sections(win)) do
        b:GetScript("OnClick")(b)
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if c and c.o and c.o.label then found[c.o.label] = c end
            end
        end
    end
    local pick = found["Name color"]
    T.eq(pick.o.get(), "classdark", "the name's color shows Class (dark)")
    T.truthy(found["Name darkness (%)"] and found["Percent darkness (%)"], "the darkness sliders")
    pick.o.set("custom")
    T.eq(inst.Settings()["name.source"], "neutral", "Solid")
    T.truthy(found["Name darkness (%)"].o.disabled(), "its darkness rests")
    ns.Workspace.Close()
    T.eq(#stub.errors, 0)
end)

-- == Party and Raid ==

local function classOf(S, rgb)
    for k, p in pairs(S.M028.classes) do
        if near3(rgb, darkOf(S, p[2])) then return k end
    end
end

T.test("classdark: Party's percent is Solid by default and takes it; Solid keeps its set color", function()
    local W = require("party_world")
    local _, ns = W.Load()
    local P, S = ns.Party, ns.Style
    T.eq(P.Settings()["percent.source"], "custom", "its default")
    T.truthy(near3(ink(P.Tile(1).Frame().text.percent), S.PARTY.percent.ink), "Solid at its own default")
    T.truthy(P.Set("percent.source", "classdark"))
    local fs = P.Tile(1).Frame().text.percent
    T.truthy(classOf(S, ink(fs)), "a class's end, darkened")
    T.truthy(P.Set("percent.shadow", true))
    isBlack(ns, P.Tile(1).Frame().text.percent, "party percent")
    T.truthy(P.Set("percent.source", nil))
    T.truthy(P.Set("percent.color", { 0.9, 0.1, 0.1 }))
    T.eq(P.Settings()["percent.source"], "custom", "back to Solid")
    fs = P.Tile(1).Frame().text.percent
    T.truthy(near3(ink(fs), { 0.9, 0.1, 0.1 }), "its color")
    isBlack(ns, fs, "a Solid percent keeps the black shadow")
    T.truthy(P.Set("percent.color", nil))
    T.truthy(P.Set("percent.source", "custom"))
    T.truthy(near3(ink(P.Tile(1).Frame().text.percent), S.PARTY.percent.ink), "Solid at its own default")
    W.Clean()
end)

T.test("classdark: Raid's name and percent take it, each by its own settings", function()
    local W = require("raid_world")
    local _, ns = W.Load({ raid = 5 })
    local R, S = ns.Raid, ns.Style
    for _, t in ipairs({ "name", "percent" }) do
        T.eq(R.Settings()[t .. ".source"], "custom", t .. ": Solid by default")
        T.truthy(R.Set(t .. ".source", "classdark"))
    end
    local f = R.Tile(1).Frame()
    T.truthy(classOf(S, ink(f.text.name)), "the name")
    T.truthy(classOf(S, ink(f.text.percent)), "the percent")
    T.truthy(R.Set("percent.shadow", true))
    isBlack(ns, R.Tile(1).Frame().text.percent, "raid percent")
    T.truthy(R.Set("name.source", "custom"))
    T.truthy(R.Set("name.color", { 0.2, 0.3, 0.9 }))
    f = R.Tile(1).Frame()
    T.truthy(near3(ink(f.text.name), { 0.2, 0.3, 0.9 }), "a set name color")
    T.truthy(classOf(S, ink(f.text.percent)), "the percent keeps its own")
    T.truthy(R.Set("percent.dark", 0.4))
    T.eq(R.Settings()["percent.dark"], 0.4)
    W.Clean()
end)

T.test("classdark: the Party and Raid pages offer the color and its darkness", function()
    local W = require("raid_world")
    local _, ns = W.Load({ raid = 5, party = true })
    local labels = {}
    for _, id in ipairs({ "party", "raid" }) do
        ns.Workspace.Open(id)
        local win = ns.Workspace.Window()
        for _, b in ipairs(T.sections(win)) do
            b:GetScript("OnClick")(b)
            for _, row in ipairs(win.page.rows) do
                for _, c in ipairs(row.controls or {}) do
                    if c and c.o and c.o.label then labels[id .. ": " .. c.o.label] = c end
                end
            end
        end
        ns.Workspace.Close()
    end
    for _, l in ipairs({ "party: Text color", "party: Darkness (%)", "raid: Name text color", "raid: Name darkness (%)",
        "raid: Percent text color", "raid: Percent darkness (%)" }) do
        T.truthy(labels[l], "a control: " .. l)
    end
    local choices = {}
    for _, c in ipairs(labels["party: Text color"].o.choices()) do choices[#choices + 1] = c[2] end
    T.eq(table.concat(choices, ", "), "Class (dark), Custom")
    W.Clean()
end)
