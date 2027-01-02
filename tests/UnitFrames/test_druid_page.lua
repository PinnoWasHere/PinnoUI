local stub = require("stub")
local L = require("druid_parity")

-- The Druid bars page (WorkspaceDruid.lua, docs/tasks/druid-bars-finish.yaml): for every class, what it says while Daylight UI's bars are
-- off, its links to Global appearance, and what the dressing does with the numbers' font and the faint part.

local function clean() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

local function titles(w)
    local out = {}
    for _, row in ipairs(w.ns.Workspace.Window().page.rows) do
        local t = row.section and row.section.o.title
        out[#out + 1] = type(t) == "function" and t() or t
    end
    return table.concat(out, "; ")
end

local function row(w, key)
    for _, r in ipairs(w.bars.Rows()) do if r.power.key == key then return r end end
end

T.test("druid page: a mage sees the sample of all three forms, and that only druids see the bars", function()
    local w = L.load({ class = "MAGE" })
    w:open("druidbars", "What shows")
    local rows = {}
    for _, f in ipairs(w.ns.WorkspaceDruidPreview.FORMS) do
        local v = w.ns.WorkspaceDruidPreview.Views()[f[1]]
        T.truthy(v and v.frame:IsShown(), f[1] .. " shows")
        for _, r in ipairs(v.d.rows) do if r.on then rows[#rows + 1] = f[1] .. " " .. r.power.key end end
    end
    T.eq(table.concat(rows, ", "), "caster rage, caster energy, cat mana, cat rage, bear mana, bear energy")
    T.truthy(w:note():find("Only druids see these bars", 1, true), w:note())
    T.isnil(next(w.ns.Druid.Cells()), "nothing live is dressed")
    T.eq(#w.ns.Player.Production.GuestKids(), 0, "nor hung on his frame")
    clean()
end)

T.test("druid page: it says so while Daylight UI's bars are off, and no longer once its switch there is on", function()
    local w = L.load({ bars = false })
    w:open("druidbars", "What shows")
    T.truthy(titles(w):find("no druid bar shows until", 1, true), titles(w))
    T.truthy(w:note():find("are off", 1, true), w:note())
    for _, e in ipairs(w:controls()) do if e.label == "Show the druid form bars" then w.ns.Controls.Set(e.c, true) end end
    w:tick(1)
    T.eq(w.DUI:Get("UnitFrames", "druid.enabled"), true, "Daylight UI's own setting")
    T.falsy(titles(w):find("no druid bar shows until", 1, true), titles(w))
    T.falsy(w:note():find("are off", 1, true), w:note())
    T.truthy(w.ns.Druid.Cells()[row(w, "rage")].shown, "and the bars are up, dressed")
    clean()
end)

T.test("druid page: the edge and the glow keep their own under Global appearance until asked", function()
    local w = L.load()
    local Links, c = w.ns.Links, w.ns.Druid.Cells()
    local function shell() return c[c[row(w, "rage")].group.head].stack end
    w:open("druidbars", "Look")
    T.near(shell().housing.last.border.size, w.ns.Style.DRUID.edgeSize, 1e-6, "fixture: the shipped edge")
    T.truthy(Links.SetGlobal("unit.healthBorderWidth", 4))
    Links.Changed("unit.healthBorderWidth")
    T.truthy(Links.SetGlobal("unit.bloom", 0.8))
    Links.Changed("unit.bloom")
    w:tick(1)
    T.near(shell().housing.last.border.size, w.ns.Style.DRUID.edgeSize, 1e-6, "its own edge")
    T.near(shell().housing.last.glow.alpha, w.ns.Style.DRUID.glowAlpha, 1e-6, "its own glow")
    T.truthy(Links.UseGlobal("druidBars", Links.Module("druidBars"), "edgeSize", function(k) return w.ns.Daylight.SetOwn("druidBars." .. k, nil) end))
    w:tick(1)
    T.near(shell().housing.last.border.size, 4, 1e-6, "the global thickness")
    w:check("with the global edge")
    w:shift("caster")
    w.ns.Daylight.SetOwn("druidBars.edgeSize", 3)
    w:tick(1)
    T.near(shell().housing.last.border.size, 3, 1e-6, "a picked one wins")
    w:clean("links")
end)

T.test("druid page: numbers take the General numbers font until Daylight UI's own for them is picked, and give it back", function()
    local w = L.load()
    local r = row(w, "rage")
    local numbers, own = w.ns.Media.FontFile(w.ns.Media.GENERAL_NUMBERS), w.DUI.Style.FontFile("uf.druid.font")
    T.truthy(numbers ~= own, "fixture: two fonts")
    T.eq((r.value:GetFont()), numbers)
    T.eq((r.label:GetFont()), own, "the names follow Daylight UI's General font, which PenUltimate UI holds")
    w.DUI:Set("UnitFrames", "druid.media.font", "arial")
    w:tick(1)
    T.eq((r.value:GetFont()), w.DUI.Style.FontFile("uf.druid.font"), "the player's pick in Daylight UI")
    w.DUI:Set("UnitFrames", "druid.media.font", "general")
    w:tick(1)
    T.eq((r.value:GetFont()), numbers)
    w.ns.Daylight.SetOwn("druidBars.enabled", false)
    w:tick(1)
    T.eq((r.value:GetFont()), own, "off: Daylight UI's")
    clean()
end)

T.test("druid page: hung under a frame from login, the faint part of Furor's chance shows past the fill", function()
    local w = L.load({ player = false })
    w:shift("caster")
    local r = row(w, "energy")
    local c = w.ns.Druid.Cells()[r]
    T.truthy(r.faint:IsShown() and r.faint:GetNumPoints() > 0, "it has a place")
    T.truthy(c.faint.face:IsShown())
    T.truthy(r.faint:GetFrameLevel() < r.bar:GetFrameLevel(), "under the fill")
    T.truthy(c.frame:GetFrameLevel() < r.faint:GetFrameLevel(), "over the housing")
    clean()
end)

T.test("druid page: a number of the secret Energy first made as Furor's rank rises has the General numbers font at once", function()
    local w = L.load({ furor = 1 })
    w:shift("cat")
    stub.EnterCombat()
    stub.units.player.power = stub.Secret(40)
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "ENERGY")
    stub.units.player.powerType, stub.units.player.powerToken = 0, "MANA"
    stub.FireEvent("UPDATE_SHAPESHIFT_FORM")
    stub.LeaveCombat()
    w:tick(1)
    local r = row(w, "energy")
    T.truthy(r.secret:IsShown(), "fixture: drawn from the secret")
    local function texts()
        local n = 0
        local numbers = w.ns.Media.FontFile(w.ns.Media.GENERAL_NUMBERS)
        for v, s in pairs(r.steps) do
            if s.text then
                n = n + 1
                T.eq((s.text:GetFont()), numbers, "number " .. (v - 1))
            end
        end
        return n
    end
    local few, laid = texts(), 0
    w.ns.Druid.OnLaid(function() laid = laid + 1 end)
    C_Traits.GetNodeInfo = function(_, id) return { entryIDs = { id }, activeRank = 5 } end
    stub.FireEvent("PLAYER_TALENT_UPDATE")
    w.ns.Druid.OnLaid(nil)
    T.eq(laid, 0, "fixture: no layout ran")
    T.truthy(texts() > few, "fixture: a higher rank made more numbers")
    clean()
end)
