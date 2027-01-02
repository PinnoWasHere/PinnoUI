local stub = require("stub")
local QW = require("questworld")
local LW = require("locworld")

-- Daylight UI's text banners and its crowd control alert in the fake game, with PenUltimate UI: load(o) -> W { DUI, ns, L (QoL's tables),
-- Q (Quests'), UF, loc (the game's own alert) }.

local W = {}
W.__index = W

W.IDS = { "level", "zone", "quest", "pull", "rep", "death", "flight", "cc" }

-- The client's font families, which both addons' texts take: each reads back as its first member.
local function families()
    _G.CreateFontFamily = function(name, members)
        local f = stub.NewWidget("Font", name)
        f:SetFont(members[1].file, members[1].height, members[1].flags)
        return f
    end
    stub.onReset = stub.onReset or {}
    table.insert(stub.onReset, function() _G.CreateFontFamily = nil end)
end

-- The client reads a text's shadow back, which PenUltimate UI's dark letters do (Render.TextColor).
local function shadows()
    local Widget = stub.Widget
    function Widget:GetShadowOffset() return unpack(rawget(self, "__shadowOffset") or { 0, 0 }) end
    function Widget:GetShadowColor() return unpack(rawget(self, "__shadowColor") or { 0, 0, 0, 0 }) end
    table.insert(stub.onReset, function() Widget.GetShadowOffset, Widget.GetShadowColor = nil, nil end)
end

function W.load(o)
    o = o or {}
    local game = QW.world({ quests = {} })
    local loc
    local DUI, ns, UF = stub.LoadPlugin({ module = true, qol = true, quests = true, skins = true, before = function()
        game()
        families()
        shadows()
        _G.FACTION_STANDING_LABEL6 = "Honored"
        stub.addonMeta.DaylightUI = { Version = o.version or "3.4" }
        stub.units.player = { name = "Pinno", class = o.class or "PALADIN", isPlayer = true }
        loc = LW.Install()
        if os.getenv("PENULTIMATEUI_GAME") == "retail" then require("bossworld").Install() end
        if o.before then o.before() end
    end })
    stub.RunTimers()
    stub.RunDrivers()
    local w = setmetatable({ DUI = DUI, ns = ns, UF = UF, L = stub.qol, Q = stub.quests, loc = loc }, W)
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
    return w
end

-- Daylight UI's tweens to their end. The timers that end a banner are left alone.
function W:settle()
    local d = self.DUI.Motion.Driver()
    for _ = 1, 120 do
        if not (d and d:GetScript("OnUpdate")) then return end
        stub.RunOnUpdate(d, 1 / 30)
    end
end

-- Shows banner id as Daylight UI does, at rest: its timers of the first second and a half have run, and none that ends it.
function W:show(id)
    stub.timeTimers = true
    if id == "level" then
        self.L.LevelUp.Play(28, 18, 15, 1, 0, 2, 0, 1, 0)
    elseif id == "zone" then
        self.L.ZoneTitle.Play("Hillsbrad Foothills", "Tarren Mill", "(Contested Territory)", self.L.ZoneTitle.COLORS.contested)
    elseif id == "quest" then
        self.Q.Progress.Show("count", "Mudsnout Gnoll slain: 5/8", true)
        self.Q.Progress.Show("done", "Mudsnout Shaman slain: 8/8", true)
        self.Q.Progress.Show("complete", "Elixir of Suffering completed.", true)
    elseif id == "pull" then
        self.UF.Pull.Start(2.5)
    elseif id == "rep" then
        self.L.RepBanner.Preview()
    elseif id == "death" then
        self.L.LastLight.Fall(true)
        for _ = 1, 25 do stub.RunOnUpdate(_G.DaylightUILastLight, 0.1) end
    elseif id == "cc" then
        local A = stub.skins.CcAlert
        local d = { GetTotalDuration = function() return 1 end, GetRemainingDuration = function() return A.SAMPLE_FILL end }
        LW.Land(self.loc, "Stunned", A.SAMPLE_ICON, A.SAMPLE_TIME, 2, d)
    else
        self.L.Flight.Welcome("Stormwind")
    end
    self:settle()
    for _ = 1, 15 do
        if id == "pull" then break end
        stub.Advance(0.1)
        stub.RunTimers()
        self:settle()
    end
end

function W:set(key, v)
    if v == nil then return end
    T.truthy(self.ns.Daylight.SetOwn("banners." .. key, v), "the write of " .. key)
end

function W:part(id, n) return self.ns.Banners.Parts(id)[n or 1] end

return W
