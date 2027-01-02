local stub = require("stub")

-- The enemy nameplates' test world (docs/tasks/p2-plates.yaml): Daylight UI with its Nameplates
-- module and PenUltimate UI on top. The game's plates are plain frames handed out by unit; units come
-- from stub.units. o.on turns the plates on (default on); o.units adds units before the load;
-- o.scale sets the UI scale (default 0.64); o.module loads Daylight UI's unit frames too.

local W = {}

-- == Restricted plates ==
--
-- The game's nameplate is a restricted region: addon code may not measure it or any region
-- anchored to it, however far down the chain (seen in game on Forever, 2026-12-16:
-- "StatusBar:GetPoint(): Action[FrameMeasurement] failed because[Can't measure restricted
-- regions]"). The stub refuses GetCenter, GetLeft, GetRect and the like already
-- (stub.RestrictRegion); this adds every other measurement Daylight UI's nameplate code never
-- makes on such a region at v3.0. Daylight UI's own calls are the evidence of what the client
-- allows, and those stay answered:
--   GetWidth, GetHeight   frames and textures (Plate.lua:1015, 1416, 1488, 2466; Body.lua:466)
--   GetEffectiveScale     frames (Manager.lua:392-395; Pixel.Px on p.hp, the border holder and
--                         the bar, Plate.lua:796, 1449, Body.lua:464)
--   GetFont               the name and guild line (Style.CopyFace from Plate.lua:1701, 1706)
-- Font strings answer no size or scale: Daylight UI never asks a plate's text for one.

local REFUSED = { "GetPoint", "GetSize", "GetScale", "GetStringWidth", "GetStringHeight",
    "GetUnboundedStringWidth", "GetWrappedWidth" }
local TEXT_REFUSED = { "GetWidth", "GetHeight", "GetEffectiveScale" }

W.REFUSED, W.TEXT_REFUSED = REFUSED, TEXT_REFUSED

-- Whether the code calling a method is addon code (a file outside any tests folder), found past
-- any C frames (pcall) as the stub finds a locked call's caller.
local function fromAddon()
    local level, info = 3, debug.getinfo(3, "S")
    while info and info.what == "C" do
        level = level + 1
        info = debug.getinfo(level, "S")
    end
    local src = info and info.source or ""
    if src:sub(1, 1) ~= "@" then return false end
    return not (src:find("[/\\]tests[/\\]") or src:find("^@%.?[/\\]?tests[/\\]"))
end

W.measureErrors = 0

local function restrict(Widget, name, textOnly)
    local own = rawget(Widget, name)
    if type(own) ~= "function" then return end
    Widget[name] = function(self, ...)
        if (not textOnly or rawget(self, "__type") == "FontString")
            and Widget.IsAnchoringRestricted(self) and fromAddon() then
            W.measureErrors = W.measureErrors + 1
            local kind = rawget(self, "__type") or "Frame"
            error(("%s:%s(): Action[FrameMeasurement] failed because[Can't measure restricted regions]: "
                .. "attempted from: %s:%s()."):format(kind, name, kind, name), 2)
        end
        return own(self, ...)
    end
end

local restricted = false
local function restrictMeasurement()
    if restricted then return end
    restricted = true
    local Widget = stub.Widget
    for _, name in ipairs(REFUSED) do restrict(Widget, name, false) end
    for _, name in ipairs(TEXT_REFUSED) do restrict(Widget, name, true) end
end

local function gamePlates()
    restrictMeasurement()
    local frames = {}
    local function newPlate(i)
        local np = CreateFrame("Frame", "NamePlate" .. i, UIParent)
        stub.RestrictRegion(np)
        np.UnitFrame = CreateFrame("Button", nil, np)
        np.UnitFrame.castBar = CreateFrame("StatusBar", nil, np.UnitFrame)
        np.UnitFrame.WidgetContainer = CreateFrame("Frame", nil, np.UnitFrame)
        np.UnitFrame.name = np.UnitFrame:CreateFontString(nil, "OVERLAY")
        function np:CanChangeHitTestPoints() return true end
        function np:SetAllHitTestPoints() end
        function np:SetHitTestPoints() end
        function np:ClearAllHitTestPoints() end
        function np:SetStackingBoundsFrame() end
        return np
    end

    -- The game refuses a unit named through another: "targettarget", "focustarget", "party1target", "nameplate1target".

    _G.C_NamePlate = { GetNamePlateForUnit = function(unit)
        if unit:find(".target$") then
            error("bad argument #1 to 'GetNamePlateForUnit' (Target-of-target unit tokens are not allowed for this call. - Usage: "
                .. "local nameplate = C_NamePlate.GetNamePlateForUnit(unitToken [, includeForbidden]))", 2)
        end
        local i = tonumber(string.match(unit, "%d+"))
        if not i or not stub.units[unit] then return nil end
        frames[i] = frames[i] or newPlate(i)
        return frames[i]
    end }
    _G.issecure = function() return false end
    _G.UnitCanAttack = function(_, u) local x = stub.units[u]; return x ~= nil and x.hostile == true end
    _G.UnitReaction = function(u) local x = stub.units[u]; return x and x.reaction end
    _G.IsInInstance = function() return false end
    _G.UnitGroupRolesAssigned = function() return "DAMAGER" end
    _G.GetCVar = _G.GetCVar or function() return "0" end
    -- C_Timer.NewTimer on the stub's timers: a handle whose Cancel keeps its callback from
    -- running. W.timers counts the handles made.
    W.timers = 0
    C_Timer.NewTimer = function(d, fn)
        W.timers = W.timers + 1
        local h = { Cancel = function(self) self.cancelled = true end,
            IsCancelled = function(self) return self.cancelled == true end }
        C_Timer.After(d, function()
            if h.cancelled then return end
            h.cancelled = true
            fn(h)
        end)
        return h
    end
    Enum.TooltipDataLineType = { QuestObjective = 8, QuestTitle = 17, QuestPlayer = 18 }
    _G.C_TooltipInfo = { GetUnit = function() return nil end }
end

W.gamePlates = gamePlates

function W.mob(name, o)
    local u = { name = name or "Dark Iron Sapper", hostile = true, reaction = 2, level = 57, health = 27,
        maxHealth = 100, pct = 27, classification = "normal" }
    for key, v in pairs(o or {}) do u[key] = v end
    return u
end

function W.hostilePlayer(name, class)
    return { name = name or "Quickblade", class = class or "ROGUE", isPlayer = true, hostile = true, reaction = 2,
        level = 60, health = 45, maxHealth = 100, pct = 45 }
end

function W.friendPlayer(name, class)
    return { name = name or "Navani", class = class or "PRIEST", isPlayer = true, friend = true, hostile = false,
        reaction = 5, level = 60, health = 90, maxHealth = 100, pct = 90 }
end

function W.friendNpc(name)
    return { name = name or "Quartermaster", friend = true, hostile = false, reaction = 5, level = 55, health = 100,
        maxHealth = 100, pct = 100 }
end

-- An attackable neutral NPC (reaction 4).
function W.neutral(name)
    return W.mob(name or "Ironhide Boar", { reaction = 4 })
end

-- An enemy pet or totem (UnitIsMinion true).
function W.minion(name)
    return W.mob(name or "Searing Totem", { minion = true, level = 1 })
end

-- Marks Daylight UI plate p forbidden, as the client does to a region it stops sharing: every
-- method but IsForbidden then fails on it, for the plate and each extra.
function W.forbid(p, ...)
    for _, f in ipairs({ p, ... }) do rawset(f, "__forbidden", true) end
end

-- Lifts W.forbid, so the stub's later timers (Daylight UI's own walks) do not trip on it.
function W.allow(...)
    for _, f in ipairs({ ... }) do rawset(f, "__forbidden", nil) end
end

-- Another plugin's nameplate painter claiming owns (a list of parts); fn paints. A handle.
function W.otherPainter(owns, fn)
    local me = rawget(_G, "DaylightUI").API.For("Claimant")
    return me.Paint("nameplate", fn or function() end, { owns = owns })
end

function W.load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ nameplates = true, module = o.module, before = function()
        gamePlates()
        stub.units = { player = { name = "Pinno", class = o.class or "MAGE", isPlayer = true, level = 60, health = 100,
            maxHealth = 100, pct = 100 } }
        for unit, u in pairs(o.units or {}) do stub.units[unit] = u end
        stub.SetScreen(5120, 1440, o.scale or 0.64)
        if o.before then o.before() end
    end })
    stub.RunTimers()
    -- Daylight UI's own friendly plates (off by default: the game draws them then).
    if o.friendly then
        DUI:Set("Nameplates", "friendly.enabled", true)
        stub.RunTimers()
    end
    if o.on ~= false then W.switch(ns, true) end
    return DUI, ns, stub.nameplates
end

function W.switch(ns, on)
    ns.mod.db.plates.enabled = on
    ns.Plates.Apply()
    stub.RunTimers()
end

-- Daylight UI's plate for unit after the game shows it.
function W.show(unit, u)
    if u then stub.units[unit] = u end
    stub.FireEvent("NAME_PLATE_UNIT_ADDED", unit)
    stub.RunTimers()
    return stub.nameplates.Manager.byUnit[unit]
end

function W.hide(unit)
    stub.FireEvent("NAME_PLATE_UNIT_REMOVED", unit)
    stub.RunTimers()
end

function W.target(unit)
    stub.units.target = unit and stub.units[unit] or nil
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    stub.RunTimers()
end

-- Every region of a Daylight UI plate, as one comparable string: shown, alpha, text and its
-- color, a texture's vertex color, file and points. PenUltimate UI's own regions (made by its files)
-- are left out, so the snapshot says what Daylight UI's plate shows.
local function regionsOf(frame, out, seen, mine)
    if seen[frame] then return end
    seen[frame] = true
    out[#out + 1] = frame
    if frame.GetRegions then for _, r in ipairs({ frame:GetRegions() }) do
        if not mine[r] then out[#out + 1] = r end
    end end
    if frame.GetChildren then for _, c in ipairs({ frame:GetChildren() }) do
        if not mine[c] then regionsOf(c, out, seen, mine) end
    end end
end

local function num(v)
    if type(v) ~= "number" then return tostring(v) end
    return string.format("%.4f", v)
end

local function describe(r)
    local parts = {}
    local function add(...) for i = 1, select("#", ...) do parts[#parts + 1] = num((select(i, ...))) end end
    if r.IsShown then add(r:IsShown() and 1 or 0) end
    if r.GetAlpha then add(r:GetAlpha()) end
    if r.GetObjectType and r:GetObjectType() == "FontString" then
        parts[#parts + 1] = tostring(stub.Plain(stub.Text(r)))
        add(r:GetTextColor())
    end
    if r.GetObjectType and r:GetObjectType() == "Texture" then
        add(r:GetVertexColor())
        parts[#parts + 1] = tostring(r:GetTexture())
    end
    if r.GetNumPoints then
        for i = 1, r:GetNumPoints() do
            local p, rel, rp, x, y = r:GetPoint(i)
            parts[#parts + 1] = tostring(p) .. tostring(rp) .. num(x) .. num(y) .. tostring(rel)
        end
    end
    return table.concat(parts, ",")
end

-- The PenUltimate UI regions on plate p (its skin's), to leave out of a snapshot.
-- The textures PenUltimate UI hangs on Daylight UI's health bar (Render.PlatePieces).
W.TEX = { "well", "face", "tap", "veil", "hatch", "ghost" }

function W.Mine(ns, p)
    local mine = {}

    -- The buffs' and debuffs' rows have tests of their own (test_plates_debuffs.lua). A friendly plate hides them.

    for _, what in ipairs({ "debuffs", "cc", "buffs", "defensives" }) do
        if p.auras and p.auras[what] then mine[p.auras[what]] = true end
    end
    local s = ns.Plates.States()[p]
    if not s then return mine end
    for _, key in ipairs(W.TEX) do
        if s.tex[key] then mine[s.tex[key]] = true end
    end
    if s.tex.inside then mine[s.tex.inside] = true end
    for _, t in pairs(s.tex.classes and s.tex.classes.face.layers or {}) do mine[t] = true end
    for _, set in ipairs({ s.tex.masks or {}, s.tex.tails or {} }) do
        for _, mk in ipairs(set) do mine[mk] = true end
    end
    for _, key in ipairs({ "root", "body", "levelBox", "rail", "words", "ghostBar" }) do
        if s[key] then mine[s[key]] = true end
    end
    if s.glow then mine[s.glow.frame] = true end
    for _, b in ipairs(s.bands) do mine[b.band.frame] = true end
    for _, h in ipairs({ s.housing, s.levelHousing, s.railHousing }) do
        if h.under then mine[h.under] = true end
        if h.well then mine[h.well] = true end
    end
    return mine
end

function W.snapshot(ns, p)
    local list, out = {}, {}
    regionsOf(p, list, {}, W.Mine(ns, p))
    for i, r in ipairs(list) do out[i] = describe(r) end
    return table.concat(out, "\n")
end

-- The drawn pieces of housing h's outline (Render.Ink): a hidden class's own lines where it has them.
function W.Outline(h)
    local ink, out = h.ink and h.ink.border, {}
    if ink and ink.core and ink.core.quads[1] and ink.core.quads[1]:IsShown() then ink = ink.core end
    for _, t in ipairs(ink and ink.quads or {}) do if t:IsShown() then out[#out + 1] = t end end
    return out
end

-- How far right the outline of a housing w wide reaches, in the frame's units.
function W.OutlineRight(h, w)
    local m = -math.huge
    for _, t in ipairs(W.Outline(h)) do
        local _, _, at, x = t:GetPoint(2)
        m = math.max(m, x + (at:find("RIGHT") and w or 0))
    end
    return m
end

return W
