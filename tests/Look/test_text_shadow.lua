local stub = require("stub")

-- The unit texts' drop shadow (docs/tasks/text-shadow.yaml): off by default on the
-- unit frames, on by default on Party and Raid. On, it is black at 90%, 1 px right and 1 down, each text
-- with its own switch, color, opacity and offset on its page.

local function player(o)
    o = o or {}
    return { name = "Pinno", class = o.class or "ROGUE", isPlayer = true, health = 3900, maxHealth = 3900,
        pct = 100, mana = 100, maxMana = 100, powerType = 3, powerToken = "ENERGY", guid = "Player-1-0000TEST", level = 60 }
end

local TEXTS = { "name", "amount", "percent", "powerText", "classLabel", "level", "t1" }

-- The Player, the shadow switched on for each text unless o.off.
local function load(o)
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player(o) })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    if not (o and o.off) then for _, t in ipairs(TEXTS) do ns.Player.Set(t .. ".shadow", true) end end
    return DUI, ns
end

local function near(a, b, what) T.near(a, b, 1e-6, what) end

-- The shadow a font string casts: its offset in physical px and its color.
local function cast(ns, fs)
    local off, c = fs.__shadowOffset or { 0, 0 }, fs.__shadowColor or { 0, 0, 0, 0 }
    local px = ns.Geometry.Px(fs, 1)
    return { x = off[1] / px, y = off[2] / px, r = c[1], g = c[2], b = c[3], a = c[4] }
end

-- The shadow as switched on: black at 90% for every text, a split Class (dark) text's included
-- (docs/tasks/text-split.yaml).
local function isDefault(ns, fs, what)
    local s = cast(ns, fs)
    near(s.x, 1, what .. ": 1 px right")
    near(s.y, -1, what .. ": 1 px down")
    T.eq(s.r + s.g + s.b, 0, what .. ": black")
    near(s.a, 0.9, what .. ": at 90%")
end

local DARK = { amount = true, percent = true }

local function isOff(ns, fs, what)
    local s = cast(ns, fs)
    T.truthy(s.x == 0 and s.y == 0 and s.a == 0, what .. ": no shadow")
end

T.test("text shadow: every Player text casts none by default and the black one when switched on", function()
    local _, bare = load({ off = true })
    for _, t in ipairs(TEXTS) do T.eq(bare.Player.Settings()[t .. ".shadow"], false, t .. ": off by default") end
    isOff(bare, bare.Player.Frame().text.percent, "percent by default")

    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    P.Set("rail.on", false)
    P.Set("showClassLabel", true)
    P.Set("showPowerText", true)
    P.Set("showLevel", true)
    P.Set("t1.show", true)
    for _, name in ipairs({ "name", "amount", "percent", "powerText", "classLabel" }) do
        T.eq(P.Settings()[name .. ".shadow"], true, name .. ": on")
        isDefault(ns, f.text[name], name, DARK[name])
    end
    isDefault(ns, f.level, "level")
    isDefault(ns, f.extra[1], "t1")
    T.eq(#stub.errors, 0)
end)

T.test("text shadow: each text's switch, color, opacity and offset are its own, with reset", function()
    local _, ns = load()
    local P, fs = ns.Player, ns.Player.Frame().text.percent
    T.truthy(P.Set("percent.shadowColor", { 0.2, 0.1, 0.4 }))
    T.truthy(P.Set("percent.shadowAlpha", 0.5))
    T.truthy(P.Set("percent.shadowX", 2))
    T.truthy(P.Set("percent.shadowY", -3))
    local s = cast(ns, fs)
    near(s.x, 2, "x")
    near(s.y, -3, "y")
    T.truthy(math.abs(s.r - 0.2) < 1e-6 and math.abs(s.b - 0.4) < 1e-6, "its color")
    near(s.a, 0.5, "its opacity")
    isDefault(ns, ns.Player.Frame().text.amount, "the amount keeps its own", true)
    P.Set("percent.shadowX", 11)
    T.eq(P.Settings()["percent.shadowX"], 10, "held at its bound")
    T.truthy(P.Set("percent.shadow", false))
    isOff(ns, fs, "switched off")
    for _, k in ipairs({ "shadow", "shadowColor", "shadowAlpha", "shadowX", "shadowY" }) do P.Reset("percent." .. k) end
    isOff(ns, fs, "reset")
    T.truthy(P.Set("percent.shadow", true))
    isDefault(ns, fs, "on again after the reset", true)
    T.eq(#stub.errors, 0)
end)

T.test("text shadow: a font change keeps the text's own shadow", function()
    local _, ns = load()
    local P, fs = ns.Player, ns.Player.Frame().text.amount
    P.Set("amount.shadowAlpha", 0.4)
    P.Set("amount.size", 20 / P.REF)
    near(cast(ns, fs).a, 0.4, "after a size change")
    P.Set("amount.outline", "OUTLINE")
    near(cast(ns, fs).a, 0.4, "after an outline change")
end)

T.test("text shadow: Porcelain keeps its texts without a shadow", function()
    local _, ns = load({ off = true })
    local P, f = ns.Player, ns.Player.Frame()
    P.Set("architecture", "porcelain")
    for _, name in ipairs({ "name", "amount", "percent" }) do
        T.eq(P.Settings()[name .. ".shadow"], false, name)
        isOff(ns, f.text[name], name)
    end
end)

T.test("text shadow: the Player page offers the look of the chosen text, live only while it is on", function()
    local _, ns = load()
    ns.Player.Set("rail.on", false)     -- the rail has a name of its own
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    local found = {}
    for _, b in ipairs(T.sections(win)) do
        b:GetScript("OnClick")(b)
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                local l = c and c.o and c.o.label
                if l == "Text shadow color" or l == "Text shadow opacity" then found[l] = c end
                if l == "Text shadow X (px)" or l == "Text shadow Y (px)" then
                    if c.o.min == -10 then found[l] = c end
                end
            end
        end
        if found["Text shadow color"] then break end
    end
    for _, l in ipairs({ "Text shadow color", "Text shadow opacity", "Text shadow X (px)", "Text shadow Y (px)" }) do
        T.truthy(found[l], "a control: " .. l)
    end
    found["Text shadow opacity"].o.set(50)
    near(ns.Player.Settings()["name.shadowAlpha"], 0.5, "the name is the chosen text")
    T.falsy(found["Text shadow opacity"].o.reset.isDefault())
    found["Text shadow opacity"].o.reset.run()
    T.truthy(found["Text shadow opacity"].o.reset.isDefault())
    ns.Player.Set("name.shadow", false)
    T.truthy(found["Text shadow color"].o.disabled(), "off: its look rests")
    ns.Workspace.Close()
end)

-- The client's font families, as far as shadows go. A family and each of its five members is a
-- font object with its own face and shadow. A string given one by SetFontObject takes its
-- shadow, and a SetFont on that family or a member later gives every string drawn through it
-- that font's shadow again: a shadow set on the string alone is lost. Seen in game (round 1):
-- after Daylight UI's game text pass and Render.RestoreFamilies at Login, the Player's amount
-- and percent cast nothing, while strings fonted after Login cast the same shadow.
local function familyClient()
    local Widget = stub.Widget
    local c, users = { saved = {} }, setmetatable({}, { __mode = "k" })
    local function font(face, size, flags, family)
        local o = { face = face, size = size, flags = flags, offset = { 0, 0 }, color = { 0, 0, 0, 0 } }
        function o:SetFont(a, b, f)
            self.face, self.size, self.flags = a, b, f
            for fs, by in pairs(users) do
                if by == self or by == family then
                    fs.__shadowOffset = { self.offset[1], self.offset[2] }
                    fs.__shadowColor = { unpack(self.color) }
                end
            end
            return true
        end
        function o:GetFont() return self.face, self.size, self.flags end
        function o:SetShadowOffset(x, y) self.offset = { x, y } end
        function o:SetShadowColor(r, g, b, a) self.color = { r, g, b, a } end
        function o:GetShadowOffset() return self.offset[1], self.offset[2] end
        function o:GetShadowColor() return unpack(self.color) end
        return o
    end
    c.saved.CreateFontFamily, c.saved.SetFontObject = _G.CreateFontFamily, Widget.SetFontObject
    _G.CreateFontFamily = function(_, list)
        if #list ~= 5 then error("unexpected number of member fonts") end
        local fam = font(list[1].file, list[1].height, list[1].flags)
        local members = {}
        for _, m in ipairs(list) do members[m.alphabet] = font(m.file, m.height, m.flags, fam) end
        function fam:GetFontObjectForAlphabet(a) return members[a] end
        return fam
    end
    Widget.SetFontObject = function(self, obj, ...)
        c.saved.SetFontObject(self, obj, ...)
        if type(obj) == "table" and obj.GetShadowOffset then
            users[self] = obj
            self.__shadowOffset = { obj:GetShadowOffset() }
            self.__shadowColor = { obj:GetShadowColor() }
        end
    end

    -- Daylight UI's game text pass puts its face on each member, then PenUltimate UI's Login puts
    -- its own back.

    function c.login(ns)
        for _, e in ipairs(ns.Render.Families()) do
            for _, m in ipairs(e.members) do e.family:GetFontObjectForAlphabet(m.alphabet):SetFont("Daylight", m.height, m.flags) end
        end
        ns.Render.RestoreFamilies()
    end
    function c.uninstall()
        _G.CreateFontFamily, Widget.SetFontObject = c.saved.CreateFontFamily, c.saved.SetFontObject
    end
    return c
end

T.test("text shadow: the Player's texts keep it through the Login font passes", function()
    local fc = familyClient()
    local ok, why = pcall(function()
        local _, ns = load()
        local f = ns.Player.Frame()
        ns.Player.Set("percent.shadowAlpha", 0.5)
        isDefault(ns, f.text.amount, "amount before Login", true)
        fc.login(ns)
        isDefault(ns, f.text.amount, "amount after Login", true)
        near(cast(ns, f.text.percent).a, 0.5, "the percent keeps its own opacity")
        near(cast(ns, f.text.percent).x, 1, "and its offset")
        ns.Player.Set("percent.shadow", false)
        fc.login(ns)
        isOff(ns, f.text.percent, "switched off")
        T.eq(#stub.errors, 0)
    end)
    fc.uninstall()
    if not ok then error(why, 0) end
end)

T.test("text shadow: a Gradient text's twin casts none, through the Login font passes too", function()
    local fc = familyClient()
    local ok, why = pcall(function()
        local _, ns = load()
        local f = ns.Player.Frame()
        T.truthy(ns.Player.Set("percent.source", "class"))
        local top = ns.Render.TextGradientState(f.text.percent).top
        T.truthy(ns.Render.TextGradientState(f.text.percent).on, "gradient on")
        fc.login(ns)
        isOff(ns, top, "the twin")
        isDefault(ns, f.text.percent, "the string under it")
    end)
    fc.uninstall()
    if not ok then error(why, 0) end
end)

T.test("text shadow: the Target's texts cast it", function()
    local TW = require("target_world")
    local _, ns = TW.load({ target = TW.mob() })
    local T2 = ns.Player.Target
    local f = T2.Frame()
    isOff(ns, f.text.percent, "target percent by default")
    T.truthy(T2.Set("percent.shadow", true))
    isDefault(ns, f.text.percent, "target percent", true)
    T.truthy(T2.Set("percent.shadowAlpha", 0.3))
    near(cast(ns, f.text.percent).a, 0.3, "its own opacity")
end)

T.test("text shadow: the target of target's name and percent cast it, the caption keeps its own", function()
    local TT = require("tot_world")
    local _, ns = TT.load({ tot = TT.ally() })
    local inst = ns.Player.TargetTarget
    local f = inst.Frame()
    for _, t in ipairs({ "name", "percent" }) do
        isOff(ns, f.text[t], "tot " .. t .. " by default")
        T.truthy(inst.Set(t .. ".shadow", true))
    end
    isDefault(ns, f.text.name, "tot name", true)
    isDefault(ns, f.text.percent, "tot percent", true)
    isOff(ns, f.text.caption, "caption")
    T.truthy(inst.Set("percent.shadowY", -2))
    near(cast(ns, f.text.percent).y, -2, "its own offset")
    ns.Workspace.Open("targettarget")
    local win = ns.Workspace.Window()
    local labels = {}
    for _, b in ipairs(T.sections(win)) do
        b:GetScript("OnClick")(b)
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if c and c.o and c.o.label then labels[c.o.label] = true end
            end
        end
    end
    ns.Workspace.Close()
    for _, t in ipairs({ "Name", "Percent" }) do
        for _, l in ipairs({ " shadow", " shadow color", " shadow opacity (%)", " shadow X (px)", " shadow Y (px)" }) do
            T.truthy(labels[t .. l], "a control: " .. t .. l)
        end
    end
end)

T.test("text shadow: Party's percent casts it, by its own settings", function()
    local W = require("party_world")
    local _, ns = W.Load()
    local P = ns.Party
    isOff(ns, P.Tile(1).Frame().text.percent, "off by default")
    T.truthy(P.Set("percent.shadow", true))
    isDefault(ns, P.Tile(1).Frame().text.percent, "party percent")
    T.truthy(P.Set("percent.shadowAlpha", 0.6))
    near(cast(ns, P.Tile(1).Frame().text.percent).a, 0.6, "its opacity")
    T.truthy(P.Set("percent.shadow", false))
    isOff(ns, P.Tile(1).Frame().text.percent, "off")
    W.Clean()
end)

T.test("text shadow: Raid's name and percent cast it, each by its own settings", function()
    local W = require("raid_world")
    local _, ns = W.Load({ raid = 5 })
    local R = ns.Raid
    local f = R.Tile(1).Frame()
    for _, t in ipairs({ "name", "percent" }) do
        isOff(ns, f.text[t], t .. ": off by default")
        T.truthy(R.Set(t .. ".shadow", true))
        isDefault(ns, R.Tile(1).Frame().text[t], "raid " .. t)
    end
    T.truthy(R.Set("name.shadowX", 2))
    near(cast(ns, R.Tile(1).Frame().text.name).x, 2, "the name's offset")
    near(cast(ns, R.Tile(1).Frame().text.percent).x, 1, "the percent keeps its own")
    T.truthy(R.Set("percent.shadow", false))
    isOff(ns, R.Tile(1).Frame().text.percent, "off")
    W.Clean()
end)
