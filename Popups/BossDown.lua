-- "K.O.!" on a beating burst with the boss's name under it, after a dungeon or raid boss dies (Study 100). Its switch, colors and sizes are on
-- the Text banners page. It is PenUltimate UI's own: Daylight UI has none.
--
-- The game's BOSS_KILL tells of it. A name the game hides is left out. The game's own boss banner is out of sight while it says the same, and
-- comes back for its list of who got what. A level up has the top of the screen first.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry, Passage, Layout, Pow = ns.Daylight, ns.Style, ns.Render, ns.Geometry, ns.Passage, ns.Layout, ns.Pow
local DB, S, P = Daylight.Banners, Style.BOSS_DOWN, Style.PLACARD
local get = ns.Banners.Get

local Boss = { KEY = "bossdown" }
ns.BossDown = Boss

local ROW
for _, b in ipairs(Style.BANNERS.banners) do if b[1] == "boss" then ROW = b end end
local BURST, CARD = ROW[3][1], nil
for _, l in ipairs(ROW[3]) do if l[1] == "Card" then CARD = l end end

local class = ns.Player.OwnClass()

local function secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end

-- == What is drawn ==

-- One on frame host's middle: { root, pow, card, name }.
local function new(host)
    local o = { root = CreateFrame("Frame", nil, host) }
    o.root:EnableMouse(false)
    o.root:SetSize(1, 1)
    local burst = CreateFrame("Frame", nil, o.root)
    burst:EnableMouse(false)
    burst:SetPoint("CENTER")
    burst:Hide()
    o.pow = Pow.New(burst)
    o.plate = CreateFrame("Frame", nil, o.root)
    o.plate:EnableMouse(false)
    o.plate:SetFrameLevel(burst:GetFrameLevel() + 1)
    o.card = Render.Placard(o.plate, "ARTWORK", 0)
    o.card.box:SetAllPoints(o.plate)
    o.name = Render.Text(o.plate)
    o.name:SetPoint("CENTER")
    o.name:SetWordWrap(false)
    return o
end

-- What Pow.Show draws o with, from settings v, for lasts seconds (nil: until it is told to go).
local function burstOf(o, v, lasts)
    return { words = BURST.text, z = v.Burst.size * DB.TextScale() / Geometry.Px(o.root, 1), text = v.Word.color, fill = v.Burst.color, wide = true, lasts = lasts }
end

-- Lays out the card of o round name.
local function layName(o, v, name)
    local scale, px = DB.TextScale(), Geometry.Px(o.plate, 1)
    local size = v.Name.size * scale / px
    Render.Font(o.name, get("font"), size, { outline = "", shadow = false })
    Render.TextColor(o.name, v.Name.color)
    o.name:SetText(name)
    local H = Geometry.Even(size * CARD.tall)
    local W = Geometry.Even(o.name:GetStringWidth() / px + 2 * size * CARD.pad)
    o.plate:SetSize(W * px, H * px)
    o.plate:ClearAllPoints()
    o.plate:SetPoint("CENTER", o.root, "CENTER", 0, -S.under * v.Burst.size * scale)
    Render.PlacardPaint(o.card, W, H, H * P.lean, H * P.lean, { color = v.Card.color, alpha = v.Card.alpha }, P)
end

local function values() return Style.BannerValues(get, ROW, class) end

-- == The live one ==

local view, watcher
local on = false
local turn, shown, since = nil, nil, 0              -- this show's own table, its name and when it came
local waiting                                       -- { name } of a boss that died while a level up showed

local function away(o)
    turn = nil
    Passage.Frame(o.plate, false)
end

-- Shows it for boss name, or nil for none the game tells.
local function play(name)
    local v, mine = values(), {}
    turn, shown, since = mine, name, GetTime()
    Passage.End(view.plate)
    view.plate:Hide()
    Pow.Show(view.pow, burstOf(view, v, S.lasts))
    if name then
        layName(view, v, name)
        C_Timer.After(S.name, function()
            if turn ~= mine then return end
            Passage.Frame(view.plate, true)
            if Passage.Moves() then Passage.Grow(view.plate, 0.3, "TOP") end
        end)
    end
    C_Timer.After(math.max(0, S.lasts - Pow.Leaves()), function() if turn == mine then away(view) end end)
end

-- A boss died: now, or once the level up that shows is over.
local function died(name)
    if DB.Leveling() then
        waiting = { name = name }
        return
    end
    play(name)
end

-- A level up came for lasts seconds. One that has only just landed comes again after it.
local function leveled(lasts)
    if not on then return end
    if turn then
        if GetTime() - since < S.again then waiting = { name = shown } end
        Pow.Leave(view.pow)
        away(view)
    end
    C_Timer.After(lasts + 1, function()
        local w = waiting
        if not (w and on) or DB.Leveling() then return end
        waiting = nil
        play(w.name)
    end)
end

-- Whether a boss that dies here is PenUltimate UI's to show.
local function here()
    local _, kind = IsInInstance()
    return on and (kind == "party" or kind == "raid")
end

-- The game's boss banner: out of sight until it has loot to list.
local banner
local function hideBanner()
    local b = rawget(_G, "BossBanner")
    if banner or not b or type(rawget(_G, "BossBanner_SetAnimState")) ~= "function" then return end
    banner = b
    hooksecurefunc("BossBanner_SetAnimState", function(self)
        if self ~= banner then return end
        local loot = (self.lootShown or 0) > 0 or self.pendingLoot ~= nil and next(self.pendingLoot) ~= nil
        self:SetAlpha((self.animState == nil or loot or not here()) and 1 or 0)
    end)
end

local function build()
    view = new(UIParent)
    view.root:SetFrameStrata("HIGH")
    view.root:SetPoint("CENTER", UIParent, "CENTER", S.home.x, S.home.y)
    view.root:SetSize(320, 200)
    view.plate:Hide()
    Layout.Mover(view.root, Boss.KEY, "PenUltimate UI boss down", S.home)
    watcher = CreateFrame("Frame")
    watcher:SetScript("OnEvent", function(_, _, _, name)
        if not here() then return end
        if secret(name) or type(name) ~= "string" or name == "" then name = nil end
        died(name)
    end)
    DB.OnLevel(leveled)
    hideBanner()
end

-- What is drawn (tests), or nil.
function Boss.Live() return view end
function Boss.On() return on end

function Boss.Apply()
    on = ns.ModuleOn("banners") and get("bossOn")
    if on and not view then build() end
    if not view then return end
    if on then
        watcher:RegisterEvent("BOSS_KILL")
        if turn then
            local v = values()
            Pow.Rest(view.pow, burstOf(view, v))
            if shown then layName(view, v, shown) end
        end
    else
        watcher:UnregisterEvent("BOSS_KILL")
        waiting = nil
        if turn then
            Pow.Leave(view.pow)
            away(view)
        end
    end
    Layout.Active(Boss.KEY, on)
end

-- == The settings' sample ==

function Boss.Sample(_, host)
    local o = new(host)
    o.root:SetPoint("CENTER")
    return { o }
end

function Boss.PaintSample(o)
    local v = values()
    Pow.Rest(o.pow, burstOf(o, v))
    layName(o, v, "Edwin VanCleef")
end

Daylight.Windows.OnSetting(function(scope, path)
    if scope == "PenUltimateUI" and type(path) == "string" and (path == "enabled" or path == "banners.enabled" or path == "banners.font" or path == "banners.size"
        or path:find("^banners%.boss")) then
        Boss.Apply()
    end
end)
ns.me.On("Login", Boss.Apply)
ns.me.On("StyleChanged", Boss.Apply)
