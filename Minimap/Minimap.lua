-- PenUltimate UI's minimap (Study 035 C, Detached Instrument; docs/tasks/p1-minimap.yaml): Daylight
-- UI's own map and data texts, drawn as a square map with a separate four-slot strip under it.
-- It ships off behind its own switch (minimap.enabled).
--
-- While the switch is on PenUltimate UI holds three plain info panel settings through one me.Override
-- (the page's map size, 250 in Daylight UI's units by default, a square map, the built-in data
-- strip off) and no look setting. With Daylight UI's quest list there and its own switch on
-- (minimap.questList), it also holds Quests matchMap off and the list's width, so the list's box
-- spans the drawn map and not the hidden box round it. A player's change to either turns that
-- switch off and leaves the map on. It hides the box round the map by drawing: each shell hidden, and hidden again from
-- its own OnShow, so Daylight UI's layouts never bring it back. Its own frames draw the class
-- border round the map and the strip's well, border and shadow (Render.Housing). Daylight UI's
-- data texts live on the strip through me.AddDataPanel, registered once per session, so their
-- tooltips, clicks and Shift+right-click menu stay Daylight UI's.
--
-- Slot text: a datatext paint (no claim) restyles our slots after each Daylight UI paint, and
-- a hook on each of our slot texts' SetText takes out the color codes, but for its warnings, Daylight UI writes again
-- in a layout or a gold count, where no paint runs. Daylight UI's font writes are held off our
-- slot texts (internal Style.HoldFont), so the asked font and size stay.
--
-- Friends in combat: Daylight UI opens the social window only through a secure button it lays
-- over the slot on hover, out of combat (DataTexts.lua 1118-1138, Windows/Cast.lua 153), and the
-- friends text has no click of its own. At a fight's start, while the game still allows it,
-- PenUltimate UI lays its own secure button over the friends slot with the same /click, and takes it
-- away when the fight ends.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry, Media, Construct = ns.Daylight, ns.Style, ns.Render, ns.Geometry, ns.Media, ns.Construct

local MM = {}
ns.Minimap = MM

MM.PANEL = "minimap"                                  -- Daylight UI saves it as PenUltimateUI:minimap
MM.SLOTS = { "gold", "friends", "guild", "played" }
MM.SPEC = { count = #MM.SLOTS, slots = MM.SLOTS, labels = true, textSize = 10 }
MM.MAP_SIZE = 250                                     -- Daylight UI units (owner, 2026-12-16)
MM.SHADOW = { spread = 1, y = -2 }                    -- Study 035: x -1, y +2, width +2

-- The game's own button behind the friends window (DataTexts.lua 1106: DT.OPENS.social).
MM.FRIENDS_BUTTON = "QuickJoinToastButton"

local function secret(v)
    local f = rawget(_G, "issecretvalue")
    return f ~= nil and f(v) == true
end

local function gameMap() return rawget(_G, "Minimap") end

local function get(key) return ns.Get("minimap." .. key) end

local function num(key, fallback)
    local v = get(key)
    return type(v) == "number" and v or fallback
end

local function rgb(key, fallback)
    local v = get(key)
    if type(v) == "table" and type(v[1]) == "number" then return { v[1], v[2], v[3] } end
    return fallback
end

-- "off", "on", "unavailable" (no info panel, no map or no hold call) or "refused".
local state = "off"
local styling = false      -- our frames drawn and our slots styled
local pending = false      -- an Apply asked in a fight, run at its end

local frames = {}          -- strip, ring, shade, keeper
local shells = {}          -- shell -> { want }
local hookedShell = {}     -- shell -> true
local covering = false
local hiding = false
local hookedText = {}      -- slot text -> true (SetText hook on)
local heldFont = {}        -- slot text -> true
local fontKey = {}         -- slot text -> the font and size last set
local busy = {}            -- slot text -> true while we set its text
local ours = {}            -- our divider textures, by index
local theirs = {}          -- Daylight UI's divider texture -> true (alpha 0 while we draw)
local paintH
local panelAdded = false
local fading = false       -- the info panel's fade followed
local laying = false       -- Daylight UI's two layouts hooked
local refused = nil        -- { path, by } of the last refusal
local questRefused = nil   -- { path, by } of a rival on a quest-list path; the map stays on
local onLayout, refuse, fitQuests, hookQuests

function MM.State() return state end

-- The held path a refusal named and the plugin holding it, or nil.
function MM.Refused() return refused end

-- The quest-list path a rival holds and the rival, or nil.
function MM.QuestsRefused() return questRefused end
function MM.Frames() return frames end

-- The held map size: the page's setting, in Daylight UI's units, on Daylight UI's own map size
-- row's range (DaylightUI_InfoPanel/Options.lua 283). step is its drag's: a typed size is held as typed.
MM.SIZE = { min = 120, max = 2800, step = 2 }

function MM.MapSize()
    local v = num("size", MM.MAP_SIZE)
    if v ~= v then return MM.MAP_SIZE end
    return math.max(MM.SIZE.min, math.min(MM.SIZE.max, v))
end

function MM.Values()
    return { ["map.size"] = MM.MapSize(), ["map.shape"] = "square", ["data.enabled"] = false }
end

-- == Place and scale: Daylight UI's info panel mover ==
--
-- The map is a child of the info panel, so it moves and scales only with the panel's mover.
-- X and Y are the mover's CENTER offset from the screen's center in UIParent units, the same
-- numbers Daylight UI's unlock editor shows. Scale is the mover's piece scale, the value its
-- unlock handle's wheel sets. Daylight UI saves both; PenUltimate UI keeps no copy.

MM.MOVER = "infopanel"

function MM.Locked() return Daylight.Mover.Locked(MM.MOVER) == true end

-- Whether a move or a reset may run now: out of combat and unlocked.
function MM.Movable()
    return not InCombatLockdown() and Daylight.Mover.Locked(MM.MOVER) == false
        and Daylight.Mover.Position(MM.MOVER) ~= nil
end

function MM.Position() return Daylight.Mover.Position(MM.MOVER) end

local afterMove

function MM.SetPosition(x, y)
    if type(x) ~= "number" or type(y) ~= "number" or not MM.Movable() then return false end
    local ok = Daylight.Mover.SetSpot(MM.MOVER, x, y)
    if ok then afterMove() end
    return ok
end

-- Back on Daylight UI's own spot for the panel; its scale stays.
function MM.ResetPosition()
    if not MM.Movable() then return false end
    local ok = Daylight.Mover.ResetPosition(MM.MOVER)
    if ok then afterMove() end
    return ok
end

function MM.Scale() return Daylight.Mover.PieceScale(MM.MOVER) end

function MM.SetScale(v)
    local ok = Daylight.Mover.SetDaylightPieceScale(MM.MOVER, v)
    if ok then afterMove() end
    return ok
end

-- The undo of a move or a scale (Controls o.keep): Daylight UI's saved value as the gesture starts,
-- put back exactly.
local function keepMover(note)
    return function()
        local back = note(MM.MOVER)
        return back and { undo = function()
            local ok = back()
            if ok then afterMove() end
            return ok
        end } or nil
    end
end
MM.KeepSpot = keepMover(Daylight.Mover.KeepSpot)
MM.KeepScale = keepMover(Daylight.Mover.KeepScale)

local function wanted() return ns.ModuleOn("minimap") end

-- Whether the quest list is held to the map (minimap.questList, on by default; missing, secret
-- or malformed reads as on).
local function questsWanted() return ns.Switch("minimap.questList", true) end

-- The player turned the switch on: a list moved by hand hangs under the map again at the next Apply, since its own spot
-- would keep it beside the map at the map's width.
local hang = false
function MM.HangQuests() hang = true end

-- Whether the quest list is one window with the map (Column.lua).
function MM.Joined() return wanted() and questsWanted() and not questRefused and ns.Switch("minimap.joined", false) end

-- Whether the data texts are shown.
function MM.StripOn() return ns.Switch("minimap.strip", true) end

-- == The box round the map, hidden by drawing ==

local function hideShell(s)
    hiding = true
    s:Hide()
    hiding = false
end

-- Daylight UI's own Show, Hide or SetShown on a shell, while covered: the state it asked.
local function asked(s, want)
    local r = shells[s]
    if covering and r and not hiding then r.want = want end
end

local function hookShell(s)
    if hookedShell[s] then return end
    hookedShell[s] = true

    -- Daylight UI showing the shell (Panel.ShowBoxes, a layout) is undone.

    s:HookScript("OnShow", function(self)
        if covering and shells[self] then hideShell(self) end
    end)

    -- Every call is noted, also one that changes nothing (a Hide on a hidden shell fires no
    -- OnHide), so the end of the cover leaves each shell as Daylight UI last asked.

    hooksecurefunc(s, "Show", function(self) asked(self, true) end)
    hooksecurefunc(s, "Hide", function(self) asked(self, false) end)
    hooksecurefunc(s, "SetShown", function(self, on) asked(self, on and true or false) end)
end

local function coverShell(s)
    if not shells[s] then shells[s] = { want = s:IsShown() == true } end
    hookShell(s)
    if s:IsShown() then hideShell(s) end
end

local function hideShells()
    covering = true
    for _, s in pairs(Daylight.Minimap.Shells()) do coverShell(s) end
end

-- Each shell back as Daylight UI last wanted it.
local function showShells()
    covering = false
    for s, r in pairs(shells) do s:SetShown(r.want) end
    shells = {}
end

-- == Our frames ==

local function newFrame(key, name, parent)
    local f = CreateFrame("Frame", name, parent)
    Render.Housing(f, { id = "minimap." .. key })
    return f
end

local function frame(key, name)
    if frames[key] then return frames[key] end
    local f = newFrame(key, name, UIParent)
    Render.HousingWatch(f.housing)
    f:SetFrameStrata("MEDIUM")
    f:Hide()
    frames[key] = f
    return f
end

local paintFrames

-- Our frames follow the map's drawn rect through their anchors at every mover and master
-- scale. A housing lays its border, well and shadow out at the size it is painted at, so each
-- size change paints it again at the new size.
local function build()
    if frames.strip then return end
    frame("ring", "PenUltimateUIMinimapBorder"):EnableMouse(false)
    frame("shade", "PenUltimateUIMinimapShadow"):EnableMouse(false)
    frame("strip", "PenUltimateUIMinimapStrip")
    for _, key in ipairs({ "ring", "shade", "strip" }) do
        frames[key]:HookScript("OnSizeChanged", function() if styling then paintFrames() end end)
    end
    frames.ring:HookScript("OnSizeChanged", function() fitQuests() end)
end

-- The frames of set f on map mm: the ring over it, the shadow under it, the strip at the gap under frame under. joined: as one window.
local function placeOn(f, mm, under, joined)
    local strata = mm:GetFrameStrata()
    local level = mm:GetFrameLevel() or 0
    local ring, shade, strip = f.ring, f.shade, f.strip
    ring:ClearAllPoints()
    ring:SetAllPoints(mm)
    Render.HousingStrata(ring.housing, strata)
    ring:SetFrameLevel(level + 10)
    shade:ClearAllPoints()
    shade:SetAllPoints(mm)
    Render.HousingStrata(shade.housing, strata)
    shade:SetFrameLevel(math.max(0, level - 1))
    local gap = Geometry.Px(strip, joined and MM.Joint() or num("gap", 6))
    strip:ClearAllPoints()
    strip:SetPoint("TOPLEFT", under, "BOTTOMLEFT", 0, -gap)
    strip:SetPoint("TOPRIGHT", under, "BOTTOMRIGHT", 0, -gap)
    strip:SetHeight(Geometry.Px(strip, num("height", 24)))
end

-- Ours on the game's map. The strip hangs under Daylight UI's meter while it docks below the map (its area's
-- bottom is the map's while the meter is folded, and follows the meter as it slides out).
local function place()
    local mm = gameMap()
    placeOn(frames, mm, Daylight.Minimap.MeterBelow() or mm, MM.Joined())
end

-- A border's color: the class pigment, else its custom color. class: the player's, asked when left out.
local function pigment(prefix, class)
    if get(prefix .. "Color") == "custom" then return rgb(prefix .. "Custom", Style.GRAPHITE) end
    local token = class
    if not class then _, token = UnitClass("player") end
    local pair = Style.MaterialPair("class", token)
    return pair and pair[1] or Style.GRAPHITE
end

local function border(prefix, token)
    return { color = pigment(prefix, token), alpha = num(prefix .. "Alpha", 1), size = num(prefix .. "Size", Style.WINDOW_RAIL.border.size),
        keyline = ns.Links.Keyline() }
end

-- The filled px of border v past the left edge and past the right edge of what wears it.
local function past(v)
    if not v or v.alpha <= 0 or v.size <= 0 then return 0, 0 end
    return -Construct.Band(v.size).from, Construct.Band(v.size, false, true).to
end

-- The px between two boxes of a joined window: the border past the first one's foot, the outer line they share and the border past the
-- second one's top. Then the px of it down to where the second one's border begins.
function MM.Joint()
    local v = border("mapBorder")
    local near, far = past(v)
    local line = Render.BoxLines(v.keyline) and v.keyline.size or 0
    return near + far + line, far + line
end

-- What every box of a joined window wears: the map's border, the strip's ground and no shadow of its own (Column.lua draws one for all).
-- With open "top" the line over the box stands in for its own, and its side lines run up to that one.
function MM.JoinedLook(open)
    local v = border("mapBorder")
    return { over = open == "top" and past(v) or nil, border = v, well = { color = rgb("wellColor", Style.MINIMAP.well), alpha = num("wellAlpha", 1) },
        shadow = { color = rgb("shadowColor", Style.MINIMAP.shadow), alpha = 0, sigma = 0, spread = 0, x = 0, y = 0 }, open = open }
end

-- The shadow of the map and what stands on it. prefix "stripShadow": the strip's own.
local function shadow(prefix)
    prefix = prefix or "shadow"
    local v = { color = rgb(prefix .. "Color", Style.MINIMAP.shadow), alpha = num(prefix .. "Alpha", Style.COMIC.drop.alpha),
        sigma = num(prefix .. "Size", 0) }
    if v.sigma <= 0 then
        v.x, v.y = Style.COMIC.drop.x, -Style.COMIC.drop.y
    else
        v.spread, v.x, v.y = MM.SHADOW.spread, 0, MM.SHADOW.y
    end
    return v
end

-- The shadow of a joined window at opacity alpha, in the shadow's own color and softness.
function MM.JoinedShadow(alpha)
    local v = shadow()
    v.alpha, v.spread = alpha, v.spread or 0
    return v
end

-- How the quest list's box lies on the map: left and right, the px it reaches past the map's sides, so the outsides of the two borders
-- are in line; box, whether PenUltimate UI draws a box on the list, which it does with Daylight UI's off too.
local function questReach()
    if MM.Joined() then return { left = 0, right = 0, box = true, hold = ns.Column.QuestHold() } end
    local own = ns.Windows.TrackerBorder()
    local l, r = past(border("mapBorder"))
    local tl, tr = past(own)
    return { left = l - tl, right = r - tr, box = own ~= nil }
end

-- A border's right and bottom sides hang from frame f's own right and bottom, whatever part of a px its size ends on.
local function pinned(f, r)
    local w, h = Geometry.SizePx(f)
    r.cut = 0
    if w and h then r.pin, r.pinY = math.floor(w / 2), math.floor(h / 2) end
    return r
end

local function paintSet(f, token, joined)
    Render.HousingPaint(f.ring.housing, pinned(f.ring, { border = border("mapBorder", token) }))
    if joined then
        Render.HousingAway(f.shade.housing)
        local r = MM.JoinedLook("top")
        Render.HousingPaint(f.strip.housing, pinned(f.strip, { well = r.well, border = border("mapBorder", token), open = r.open, over = r.over }))
        return
    end
    Render.HousingPaint(f.shade.housing, { cut = 0, shadow = shadow() })
    Render.HousingPaint(f.strip.housing, pinned(f.strip, {
        well = { color = rgb("wellColor", Style.MINIMAP.well), alpha = num("wellAlpha", 1) },
        border = border("stripBorder", token), shadow = shadow("stripShadow") }))
end

-- == The zone name's tag ==
--
-- The zone name stands on a tag tucked into the map's top left corner, as a window's title does: white, or the color Daylight UI gives a
-- zone of one side, a sanctuary or the player's own pick. The coordinates go to the bottom left corner, beside the game's queue eye while
-- it is there. The envelope stands under the tag (MM.TagFoot).

-- letters: how much larger than Daylight UI's size the name is drawn, since the tag's face is low and narrow. A name too long for the
-- map's width goes down to that size before it is cut, to the slack share of the room, since a font's size is
-- rounded. The tag's height and the room at each side of the name are shares of that size,
-- keep the map's units left free at its right for the corner buttons, inset the px between the coordinates and the border.
MM.TAG = { letters = 1.35, slack = 0.96, tall = 1.75, pad = 0.55, keep = 28, inset = 6 }

local zoned = setmetatable({}, { __mode = "k" })     -- zone text -> { cell, color, on }
local inking = false

local function zoneInk(fs, c)
    inking = true
    Render.TextColor(fs, c, 1)
    inking = false
end

local function zoneFill(o)
    local C = Style.COMIC
    local color = Daylight.Minimap.PlainZone(o.color) and C.paper or o.color
    Render.CellPaint(o.cell, o.w, o.h, o.h * C.tag.lean, "corner", { color = color, alpha = o.look.alpha },
        { color = C.ink, alpha = 1, size = C.tag.line })
end

-- Daylight UI's own color for the name goes on the tag, also while it blends from one zone's to the next.
local function zoneTold(fs, r, g, b)
    local o = zoned[fs]
    if inking or not (o and o.on) or secret(r) or secret(g) or secret(b) then return end
    o.color = { r, g, b }
    zoneFill(o)
    zoneInk(fs, o.look.text)
end

-- Takes the tag of zone text fs away and centers it and the coordinates again. Their places are Daylight UI's to give back
-- (Daylight.Minimap.PlaceTexts). Whether there was a tag.
function MM.ZoneOff(fs, coords)
    local o = zoned[fs]
    if not (o and o.on) then return false end
    o.on = false
    Render.CellAway(o.cell)
    Daylight.Windows.PlainFace(fs, false)
    fs:SetJustifyH("CENTER")
    if coords then coords.text:SetJustifyH("CENTER") end
    zoneInk(fs, o.color)
    return true
end

-- The px map border's fill reaches into the map.
local function borderIn() return select(2, past(border("mapBorder"))) end

-- The coordinates in map mm's bottom left corner, beside the queue eye while it stands there.
local function placeCoords(coords, mm, eye)
    local inset = Geometry.Px(coords, borderIn() + MM.TAG.inset)
    coords.text:SetJustifyH("LEFT")
    coords:ClearAllPoints()
    if eye and eye:IsShown() then
        coords:SetPoint("BOTTOMLEFT", eye, "BOTTOMRIGHT", inset, inset)
    else
        coords:SetPoint("BOTTOMLEFT", mm, "BOTTOMLEFT", inset, inset)
    end
end

-- Puts zone name fs on its tag on map mm, and the coordinates' frame coords (nil: none) in their corner. False with no tag drawn while
-- the tags are off or the name is empty.
function MM.ZoneTag(fs, mm, coords, eye)
    MM.ZoneOff(fs, coords)
    local look, host, C, T = ns.Links.TitleTag(), fs:GetParent(), Style.COMIC, MM.TAG
    local r, g, b = fs:GetTextColor()
    if not look or secret(r) then return false end
    local face = Media.FontFile(Style.TYPE.title.font)
    local _, size = fs:GetFont()
    Daylight.Windows.PlainFace(fs, true, face, nil, T.letters)
    local wide = fs:GetUnboundedStringWidth()
    if secret(size) or secret(wide) or type(size) ~= "number" or type(wide) ~= "number" or wide <= 0 then
        Daylight.Windows.PlainFace(fs, false)
        return false
    end
    local o = zoned[fs]
    if not o then
        o = { cell = Render.Cell(host, "BACKGROUND", 1) }
        zoned[fs] = o
        hooksecurefunc(fs, "SetTextColor", zoneTold)
    end
    local px, v = Geometry.Px(host, 1), borderIn()
    size = size / px
    local pad = math.floor(size * T.pad + 0.5)
    o.h = math.floor(size * T.tall + 0.5)
    local ends = pad + o.h * C.tag.lean
    local room = (mm:GetWidth() - T.keep) / px - v - pad - ends
    if wide / px + 1 > room then
        Daylight.Windows.PlainFace(fs, false)
        Daylight.Windows.PlainFace(fs, true, face, nil, math.max(1, T.letters * T.slack * room * px / wide))
        wide = fs:GetUnboundedStringWidth()
    end
    local text = math.max(1, math.ceil(math.min(wide / px + 1, room)))
    o.color, o.look, o.on = { r, g, b }, look, true
    o.w = math.floor(pad + text + ends + 0.5)
    fs:SetJustifyH("LEFT")
    host:ClearAllPoints()
    host:SetPoint("TOPLEFT", mm, "TOPLEFT", (v + pad) * px, -v * px)
    host:SetSize(text * px, (o.h - C.tag.line) * px)      -- the letters stand clear of the line under them
    o.cell.box:ClearAllPoints()
    o.cell.box:SetPoint("TOPLEFT", host, "TOPLEFT", -pad * px, 0)
    o.cell.box:SetSize(o.w * px, o.h * px)
    zoneFill(o)
    zoneInk(fs, look.text)
    if coords then placeCoords(coords, mm, eye) end
    return true
end

-- How far zone text fs's tag reaches down from the map's top, in px: 0 while there is none.
function MM.TagFoot(fs)
    local o = fs and zoned[fs]
    return o and o.on and borderIn() + o.h or 0
end

local zoneHooked, eyeHooked = false, false
local placeMail
local function paintZone()
    local fs, coords = Daylight.Minimap.ZoneText()
    local mm, eye, old = gameMap(), rawget(_G, "QueueStatusButton"), MM.zone
    if eye and not eyeHooked then
        eyeHooked = true
        local function moved() if MM.zone then paintZone() end end
        eye:HookScript("OnShow", moved)
        eye:HookScript("OnHide", moved)
    end
    MM.zone = styling and fs and MM.ZoneTag(fs, mm, coords, eye) and fs or nil
    if old and not MM.zone then
        MM.ZoneOff(old, coords)
        Daylight.Minimap.PlaceTexts(mm)
    end
    placeMail()
end

-- == New mail ==
--
-- An envelope of ours in Daylight UI's own frame for it, so it shows, fades and answers the mouse as Daylight UI's does.

MM.MAIL = { size = 30, clear = 3, drop = 1 / 16,         -- its shadow's way down, a share of its width
    settle = 5 }                                      -- seconds after a loading screen in which mail is not new

-- The envelope's width in px: the even sizes it is drawn for.
function MM.MailSize()
    local M = Media.MAIL
    local v = num("mailSize", MM.MAIL.size)
    if v ~= v then v = MM.MAIL.size end
    return math.floor(math.max(M.min, math.min(M.max, v)) / M.step + 0.5) * M.step
end

local function mailColor() return rgb("mailColor", Style.MINIMAP.mail) end

-- Puts the envelope at its size in f's textures: its paper's three tones, its lines and its shape. Its width and height in px.
local function layMail(f)
    local wide = MM.MailSize()
    local lines, tints, shape, tall, canvas = Media.MailIcon(wide)
    local function lay(t, file)
        t:SetTexture(file, "CLAMP", "CLAMP", "NEAREST")   -- texel for pixel, wherever the map stands
        t:SetTexCoord(0, wide / canvas, 0, tall / canvas)
    end
    lay(f.fill, tints.fill)
    lay(f.ink, lines)
    lay(f.light, tints.light)
    lay(f.dark, tints.dark)
    lay(f.shade, shape)
    return wide, tall
end

local function newMail(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:EnableMouse(false)
    f.shade = Render.Solid(f, "BACKGROUND", 0)
    for i, part in ipairs({ "fill", "light", "dark", "ink" }) do
        f[part] = Render.Solid(f, "ARTWORK", i - 1)
        f[part]:SetAllPoints(f)
    end
    return f
end

-- Puts envelope f in map mm's top left corner, clear of the border there: under the tag of zone text zone, or as far from the map's
-- top as from its left. token: the player's class, asked when left out.
local function placeMailOn(f, mm, token, zone)
    local inset = Geometry.Snap(Daylight.Minimap.MailInset() / Geometry.Px(mm, 1))
    local rail = border("mapBorder", token)
    if rail.alpha > 0 and rail.size > 0 then inset = math.max(inset, Construct.Band(rail.size).to + MM.MAIL.clear) end
    local foot = MM.TagFoot(zone)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", mm, "TOPLEFT", Geometry.Px(f, inset), -Geometry.Px(f, foot > 0 and foot + MM.MAIL.clear or inset))
end

-- The tag comes, goes and grows after the envelope is painted: at login the zone has no name yet.
placeMail = function()
    if styling and frames.mail then placeMailOn(frames.mail, gameMap(), nil, MM.zone) end
end

-- Draws envelope f on map mm (placeMailOn).
local function paintMailOn(f, mm, token, zone)
    local wide, tall = layMail(f)
    placeMailOn(f, mm, token, zone)
    f:SetSize(Geometry.Px(f, wide), Geometry.Px(f, tall))
    f:SetFrameLevel((mm:GetFrameLevel() or 0) + 6)
    local alpha, drop, down = num("mailAlpha", 1), shadow(), Geometry.Px(f, math.floor(wide * MM.MAIL.drop + 0.5))
    f.shade:ClearAllPoints()
    f.shade:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -down)
    f.shade:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, -down)
    Render.Paint(f.shade, drop.color, drop.alpha * alpha)
    Render.Tones(f, mailColor(), alpha)
    Render.Paint(f.ink, Style.TINT_WHITE, alpha)
end

local mailH
local mailPopped = false          -- the envelope went with an ending, while Daylight UI's frame for it still fades
local function dressMail(glyph, case)
    ns.Passage.Frame(glyph, not styling)
    if not styling then
        if frames.mail then ns.Passage.Frame(frames.mail, false) end
        return
    end
    if not frames.mail then
        frames.mail = newMail(case)
        frames.mail:Hide()
    end
    paintMailOn(frames.mail, gameMap(), nil, MM.zone)
    ns.Passage.Frame(frames.mail, not mailPopped)
end

local function paintMail()
    mailH = mailH or Daylight.Minimap.OnMail(dressMail)
    Daylight.Minimap.PaintMail()
end

-- The envelope's picture, from back to front.
local function mailArt(f) return { f.shade, f.fill, f.light, f.dark, f.ink } end

-- Mail came: the envelope pops up and shakes. The last was read: it ends as Global appearance, Endings says, or fades with Daylight UI's
-- frame where that plays nothing.
local function mailTurned(on)
    local f = frames.mail
    mailPopped = false
    if not (styling and f) then return end
    if on then return ns.Moves.Mail(f, mailArt(f)) end
    mailPopped = ns.Passage.Shown(f) and ns.Moves.Gone(f, mailArt(f), mailColor())
end

-- == The small buttons on the map ==
--
-- The calendar, the tracking button, the drawer's button and what is in the drawer stand on the map with no box. Each is an icon of ours in
-- place of Daylight UI's (the calendar's is the day's number), with an ink outline and a shadow in its own shape, in a color of their own.
-- Under the pointer or with its menu open it eases to the envelope's color and rises off its shadow. An addon's own icon keeps its art,
-- gets the outline and the shadow, and rises.

-- icon and number: their size in the map's units. The rest in px: how far one rises, its shadow's way down and an addon icon's outline.
MM.BUTTON = { icon = 20, number = 16, rise = 2, drop = 1, ink = 2 }

local buttons = {}         -- Daylight UI's button -> { icon, paint, theirs }
local buttonH, drawerH

local function buttonColor(share) return Style.Toward(rgb("buttonColor", Style.MINIMAP.text), mailColor(), share) end
local function rise(share) return math.floor(MM.BUTTON.rise * share + 0.5) end

local function paintIcon(r, share)
    local f, host = r.f, r.host
    local n = Media.IconSize(MM.BUTTON.icon / Geometry.Px(f, 1))
    local w, h = Geometry.SizePx(host)
    local x, y, drop = math.floor(((w or n) - n) / 2), math.floor(((h or n) - n) / 2), shadow()
    local _, px, canvas, _, shade = Media.Icon(r.icon, n)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", host, "TOPLEFT", Geometry.Px(f, x), -Geometry.Px(f, y))
    f:SetSize(Geometry.Px(f, n), Geometry.Px(f, n))
    f.face:ClearAllPoints()
    f.face:SetPoint("TOPLEFT", f, "TOPLEFT", 0, Geometry.Px(f, rise(share)))
    f.face:SetSize(f:GetSize())
    f.shade:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -Geometry.Px(f, MM.BUTTON.drop))
    f.shade:SetSize(f:GetSize())
    f.shade:SetTexture(shade, "CLAMP", "CLAMP", "NEAREST")
    f.shade:SetTexCoord(0, px / canvas, 0, px / canvas)
    Render.Paint(f.shade, drop.color, drop.alpha)
    Render.TintedIconPaint(f.face, r.icon, n, buttonColor(share), 1, true)
end

local function paintNumber(r, share)
    local f, up, drop = r.f, rise(share), shadow()
    f.text:SetPoint("CENTER", f, "CENTER", 0, Geometry.Px(f, up))
    Render.Font(f.text, Style.TYPE.title.font, math.floor(MM.BUTTON.number / Geometry.Px(f, 1) + 0.5),
        { outline = "OUTLINE", shadow = { color = drop.color, alpha = drop.alpha, x = 0, y = -MM.BUTTON.drop - up } })
    f.text:SetText(r.theirs[1]:GetText() or "")
    Render.TextColor(f.text, buttonColor(share), 1)
end

-- An addon's icon lies in its button as Daylight UI put it: inset units in from each side.
local function paintAddon(r, share)
    local f, icon, inset, drop = r.f, r.art, 2, shadow()
    local up, ink, down = Geometry.Px(f, rise(share)), Geometry.Px(f, MM.BUTTON.ink), Geometry.Px(f, MM.BUTTON.drop)
    icon:SetPoint("TOPLEFT", r.host, "TOPLEFT", inset, up - inset)
    icon:SetPoint("BOTTOMRIGHT", r.host, "BOTTOMRIGHT", -inset, up + inset)
    f:SetAllPoints(r.host)
    f.back:SetPoint("TOPLEFT", icon, "TOPLEFT", -ink, ink)
    f.back:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", ink, -ink)
    f.shade:SetPoint("TOPLEFT", f, "TOPLEFT", inset - ink, ink - inset - down)
    f.shade:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", ink - inset, inset - ink - down)
    Render.Paint(f.back, Style.COMIC.ink, 1)
    Render.Paint(f.shade, drop.color, drop.alpha)
end

local function newButton(host, paint, icon, theirs)
    local r = { host = host, paint = paint, icon = icon, theirs = theirs }
    local f = CreateFrame("Frame", nil, paint == paintAddon and host:GetParent() or host)
    f:EnableMouse(false)
    f:Hide()
    r.f = f
    if paint == paintNumber then
        f:SetAllPoints(host)
        f.text = Render.Text(f)
    else
        f.shade = Render.Solid(f, "BACKGROUND", 0)
        if icon then
            f.face = Render.TintedIcon(f)
            f.face:Show()
        else
            f.back = Render.Solid(f, "BACKGROUND", 1)
            f:SetFrameLevel(math.max(0, host:GetFrameLevel() - 1))
        end
    end
    buttons[host] = r
    return r
end

-- Draws button r, lit or on its way there, or gives Daylight UI's own back.
local function showButton(r, lit)
    for _, t in ipairs(r.theirs) do ns.Passage.Frame(t, not styling) end
    if styling then
        local function paint(_, share) r.paint(r, share) end
        ns.Passage.Light(r, lit, paint)
        paint(r, ns.Passage.Lit(r))
    elseif r.paint == paintAddon then
        ns.Passage.Light(r, false, function(_, share) r.paint(r, share) end, true)
    end
    ns.Passage.Frame(r.f, styling)
end

local function paintButton(d)
    if not (styling or buttons[d.case]) then return end
    if styling and d.shell then coverShell(d.shell) end
    local r = buttons[d.case]
    if not r then
        local day = d.kind == "calendar"
        r = newButton(d.case, day and paintNumber or paintIcon, not day and "search" or nil, { d.glyph })
        frames[day and "calendar" or "search"] = r.f
    end
    r.lit = d.lit == true
    showButton(r, r.lit)
end

local paintDrawer

-- Follows the pointer on button b of the drawer, whose record is r.
local function watchButton(b, r)
    local function over(on)
        return function()
            r.over = on
            if styling then paintDrawer() end
        end
    end
    b:HookScript("OnEnter", over(true))
    b:HookScript("OnLeave", over(false))
end

paintDrawer = function()
    local D = Daylight.Minimap.Drawer()
    if not D then return end
    if styling then for _, s in ipairs(D.boxes) do coverShell(s) end end
    local r = buttons[D.button]
    if not r then
        if not styling then return end
        r = newButton(D.button, paintIcon, "addons", D.dots)
        frames.drawer = r.f
        watchButton(D.button, r)
    end
    r.lit = D.lit
    showButton(r, r.lit)
    for _, it in ipairs(D.items) do
        r = buttons[it.button]
        if not r and styling and it.icon then
            r = newButton(it.button, it.menu and paintIcon or paintAddon, it.menu and "puzzle" or nil, it.menu and { it.icon } or {})
            r.art = it.icon
            watchButton(it.button, r)
        end
        if r then
            r.lit = r.over
            showButton(r, r.lit == true)
        end
    end
end

-- Every button drawn before, again, and the drawer.
local function dressButtons()
    buttonH = buttonH or Daylight.Minimap.OnButton(paintButton)
    drawerH = drawerH or Daylight.Minimap.OnDrawer(paintDrawer)
    for _, key in ipairs({ "search", "calendar" }) do
        local f = frames[key]
        local r = f and buttons[f:GetParent()]
        if r then showButton(r, r.lit) end
    end
    paintDrawer()
end

-- New mail is the game's word going from none to some. After a loading screen the game tells again what already waits, so
-- its word there is only noted.
local mailWaits, settling = true, nil

local function hasMail()
    local f = rawget(_G, "HasNewMail")
    return f ~= nil and f() == true
end

local function mailTold()
    local had = mailWaits
    mailWaits = hasMail()
    if mailWaits ~= had and not settling then
        mailTurned(mailWaits)
    elseif mailWaits and mailPopped then
        mailPopped = false
        paintMail()
    end
end

local function settleMail()
    if settling then settling:Cancel() end
    settling = C_Timer.NewTimer(MM.MAIL.settle, function()
        settling = nil
        mailWaits = hasMail()
    end)
end

paintFrames = function()
    paintSet(frames, nil, MM.Joined())
    paintZone()
    paintMail()
    dressButtons()
end

-- After the panel moved or scaled: our frames placed and painted on the map's new rect.
afterMove = function()
    if not styling then return end
    place()
    paintFrames()
    ns.Column.Apply()
    fitQuests()
    Daylight.Minimap.PlaceQuests()
end

local function showFrames(on)
    for _, key in ipairs({ "ring", "shade", "strip" }) do
        local f = frames[key]
        if f then f:SetShown(on and (key ~= "strip" or MM.StripOn())) end
    end
end

-- == The info panel's fade ==
--
-- The border and the shadow fade as the map does, and the strip as the panel its texts are from.

local function followFade()
    if not styling then return end
    local mm = gameMap()
    local own, a = mm:IsIgnoringParentAlpha(), mm:GetAlpha()
    if secret(own) or secret(a) then return end
    for _, f in ipairs({ frames.ring, frames.shade }) do
        f:SetIgnoreParentAlpha(own)
        f:SetAlpha(a)
    end
    frames.strip:SetAlpha(Daylight.Minimap.PanelAlpha())
end

-- The strip lies outside the panel, so the mouse on it is told to the panel until it leaves.
local HOVER_TICK = 0.1
local hovering

local function hover()
    if hovering or not styling then return end
    hovering = C_Timer.NewTicker(HOVER_TICK, function()
        if styling and frames.strip:IsVisible() and frames.strip:IsMouseOver() then return Daylight.Minimap.Hover(true) end
        hovering:Cancel()
        hovering = nil
        Daylight.Minimap.Hover(false)
    end)
    Daylight.Minimap.Hover(true)
end

local hovered = {}         -- strip or slot -> true (OnEnter hooked)
local function watchHover(f)
    if hovered[f] then return end
    hovered[f] = true
    f:HookScript("OnEnter", hover)
end

-- == Daylight UI's slots on our strip ==

-- The slots in strip order: Daylight UI's Buttons on the strip with a text (fields key and text,
-- internal). Daylight UI makes them in slot order on our frame, so the children's order is it.
local function slotsOn(strip)
    local out = {}
    if not strip then return out end
    for _, c in ipairs({ strip:GetChildren() }) do
        if type(rawget(c, "text")) == "table" and c:IsShown() then out[#out + 1] = c end
    end
    return out
end
function MM.Slots() return slotsOn(frames.strip) end

local function plainText(fs)
    local t = fs:GetText()
    if secret(t) or type(t) ~= "string" then return nil end
    return t
end

-- t without color codes, but for the colors in keep ("RRGGBB").
local function uncoded(t, keep)
    local kept = false
    return (t:gsub("|([cr])(%x?%x?%x?%x?%x?%x?%x?%x?)", function(kind, hex)
        if kind == "r" then
            local close = kept and "|r" or ""
            kept = false
            return close .. hex
        end
        if #hex < 8 then return nil end
        kept = keep ~= nil and keep[hex:sub(3):upper()] == true
        return kept and "|c" .. hex or ""
    end))
end

-- Takes Daylight UI's color codes out of a slot's text but for its warnings, so the text color shows.
local function uncode(fs)
    if busy[fs] or not styling then return end
    local t = plainText(fs)
    if not (t and t:find("|c", 1, true)) then return end
    local want = uncoded(t, Daylight.Minimap.Warnings())
    if want == t then return end
    busy[fs] = true
    fs:SetText(want)
    busy[fs] = nil
end

local function watchText(fs)
    if hookedText[fs] then return end
    hookedText[fs] = true
    hooksecurefunc(fs, "SetText", function(self) uncode(self) end)
end

local function fontOn(fs, held, keys)
    if not held[fs] and Daylight.Minimap.HoldFont(fs, true) then held[fs] = true end
    local key, px = get("textFont") or Style.MINIMAP.font, num("textSize", 12)
    local want = tostring(Media.FontFile(key)) .. "|" .. px .. "|" .. tostring(Geometry.Px(fs, px))
    if keys[fs] == want then return false end
    Render.Font(fs, key, px)
    keys[fs] = want
    return true
end

-- Slot text fs in our font, color and place. True when the font or size changed.
local function ink(fs, held, keys)
    local changed = fontOn(fs, held, keys)
    Render.TextColor(fs, rgb("textColor", Style.MINIMAP.text), num("textAlpha", 1))
    fs:SetJustifyH("CENTER")
    return changed
end

-- True when the slot's font or size changed, so the slots are measured again.
local function restyle(s)
    local fs = rawget(s, "text")
    if not (type(fs) == "table" and fs.SetText) then return false end
    watchText(fs)
    watchHover(s)
    uncode(fs)
    return ink(fs, heldFont, fontKey)
end

-- Daylight UI's dividers: the ARTWORK textures on strip that are not own.
local function theirDividers(strip, own)
    local out = {}
    local well = strip.housing and strip.housing.well
    local mine = {}
    for _, t in ipairs(own) do mine[t] = true end
    for _, r in ipairs({ strip:GetRegions() }) do
        if r ~= well and not mine[r] and r:GetObjectType() == "Texture" and r:GetDrawLayer() == "ARTWORK" then
            out[#out + 1] = r
        end
    end
    return out
end

-- Our dividers on strip, kept in own: one at the left edge of each slot after the first, inset from top and
-- bottom. Daylight UI's stay laid out at alpha 0, noted in hidden.
local function dividersOn(strip, own, hidden)
    for _, t in ipairs(theirDividers(strip, own)) do
        hidden[t] = true
        t:SetAlpha(0)
    end
    local slots = slotsOn(strip)
    local c, a = rgb("dividerColor", Style.MINIMAP.divider), num("dividerAlpha", 0.8)
    local w = Geometry.Px(strip, num("dividerSize", 1))
    local inset = Geometry.Px(strip, num("dividerInset", 5))
    local n = 0
    for i = 2, #slots do
        n = n + 1
        local t = own[n]
        if not t then
            t = Render.Solid(strip, "ARTWORK", 2)
            own[n] = t
        end
        Render.Paint(t, c, a)
        t:ClearAllPoints()
        t:SetPoint("TOP", slots[i], "TOPLEFT", 0, -inset)
        t:SetPoint("BOTTOM", slots[i], "BOTTOMLEFT", 0, inset)
        t:SetWidth(w)
        t:Show()
    end
    for i = n + 1, #own do own[i]:Hide() end
end

local function dividers() dividersOn(frames.strip, ours, theirs) end

local watchKeeper

-- After each layout of our slots: our dividers at their edges, the friends button checked.
local function laidOut()
    if not styling then return end
    dividers()
    watchKeeper()
end

-- A new font or size: the slots measured again at once (Daylight UI's layout, then laidOut).
local function remeasure()
    Daylight.Minimap.Relayout(MM.PANEL)
    laidOut()
end

local function restyleAll()
    if not styling then return end
    local changed = false
    for _, s in ipairs(MM.Slots()) do
        if restyle(s) then changed = true end
    end
    if changed then remeasure() else laidOut() end
end

-- After each Daylight UI paint of a data text: ours restyled, the rest left alone.
local function painter(slot)
    if not (styling and frames.strip and slot and slot:GetParent() == frames.strip) then return end
    if restyle(slot) then remeasure() else laidOut() end
end

-- Daylight UI's own font and dividers back on our slots.
local function unstyle()
    for fs in pairs(heldFont) do Daylight.Minimap.HoldFont(fs, false) end
    heldFont, fontKey = {}, {}
    for t in pairs(theirs) do t:SetAlpha(1) end
    theirs = {}
    for _, t in ipairs(ours) do t:Hide() end
end

-- == Friends in combat ==

function MM.FriendsSlot()
    for _, s in ipairs(MM.Slots()) do
        if rawget(s, "key") == "friends" then return s end
    end
    return nil
end

-- Our secure button, made out of combat with its /click; laid over the friends slot only while
-- a fight lasts.
local function keeper()
    if frames.keeper then return frames.keeper end
    if InCombatLockdown() then return nil end
    local b = CreateFrame("Button", "PenUltimateUIMinimapFriends", UIParent, "SecureActionButtonTemplate")
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type1", "macro")
    b:SetAttribute("macrotext1", "/click " .. MM.FRIENDS_BUTTON)
    b:Hide()

    -- The slot's own hover (internal fields enter and leave, kept for a secure button laid
    -- over it, DataTexts.lua 2047) and its right click (the Shift+right-click menu).

    b:SetScript("OnEnter", function(self)
        local s = self.slot
        local f = s and rawget(s, "enter")
        if type(f) == "function" then f(s) end
    end)
    b:SetScript("OnLeave", function(self)
        local s = self.slot
        local f = s and rawget(s, "leave")
        if type(f) == "function" then f(s) end
    end)
    b:SetScript("PostClick", function(self, button)
        local s = self.slot
        if button ~= "RightButton" or not s then return end
        local h = s:GetScript("OnClick")
        if h then h(s, button) end
    end)
    frames.keeper = b
    return b
end

-- The slot of our strip under the mouse, or nil.
local function slotUnder()
    for _, s in ipairs(MM.Slots()) do
        if s:IsMouseOver() then return s end
    end
    return nil
end

-- The stand-down. In a fight the game refuses an addon's Hide, EnableMouse, SetPoint and
-- SetAttribute on the secure button, and a secure snippet cannot read our plain frames
-- (RestrictedFrames.lua GetHandleFrame), so no state driver or snippet can know the slot moved.
-- This plain frame of ours, which the game lets us show in a fight, lies over the button and
-- takes its clicks and hover, so the /click never runs. It hands them to the slot under it, as
-- Daylight UI's own strip does in a fight.
local function blocker()
    if frames.blocker then return frames.blocker end
    local f = CreateFrame("Button", nil, UIParent)
    f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    f:Hide()

    -- The hover follows the pointer from slot to slot while it stays on the blocker, as a click
    -- does: the old slot's leave, then the new slot's enter.

    local function hover(self, s)
        local was = self.over
        if s == was then return end
        self.over = s
        local run = was and rawget(was, "leave")
        if type(run) == "function" then run(was) end
        run = s and rawget(s, "enter")
        if type(run) == "function" then run(s) end
    end
    f:SetScript("OnEnter", function(self)
        hover(self, slotUnder())
        self:SetScript("OnUpdate", function(me) hover(me, slotUnder()) end)
    end)
    f:SetScript("OnLeave", function(self)
        self:SetScript("OnUpdate", nil)
        hover(self, nil)
    end)
    f:SetScript("OnHide", function(self)
        self:SetScript("OnUpdate", nil)
        hover(self, nil)
    end)
    f:SetScript("OnClick", function(_, button)
        local s = slotUnder()
        local h = s and s:GetScript("OnClick")
        if h then h(s, button) end
    end)
    frames.blocker = f
    return f
end

-- The slot's rect in UIParent's units: left, bottom, width, height; nil when any edge or scale
-- is unreadable.
local function rectOf(s)
    local v = { s:GetLeft(), s:GetBottom(), s:GetRight(), s:GetTop(), s:GetEffectiveScale(),
        UIParent:GetEffectiveScale() }
    for i = 1, 6 do
        if type(v[i]) ~= "number" or secret(v[i]) then return nil end
    end
    local l, b, r, t, es, us = v[1], v[2], v[3], v[4], v[5], v[6]
    if us == 0 then return nil end
    local k = es / us
    return l * k, b * k, (r - l) * k, (t - b) * k
end

local function near(a, b) return math.abs(a - b) < 0.5 end

-- Whether the button still lies on the friends slot it was laid on, on a shown strip.
local function onFriends(b)
    if not (styling and frames.strip and frames.strip:IsVisible() and b.rect) then return false end
    local s = MM.FriendsSlot()
    if s == nil or s ~= b.slot then return false end
    local l, bottom, w, h = rectOf(s)
    local r = b.rect
    return l ~= nil and near(l, r[1]) and near(bottom, r[2]) and near(w, r[3]) and near(h, r[4])
end

local function standDown(b)
    if b.down then return end
    b.down = true
    local f, r = blocker(), b.rect
    f:SetFrameStrata(b:GetFrameStrata())
    f:SetFrameLevel((b:GetFrameLevel() or 0) + 10)
    f:ClearAllPoints()
    f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", r[1], r[2])
    f:SetSize(r[3], r[4])
    f:Show()
end

-- Lays the button on the friends slot, or takes it away. Only out of the lockdown: at
-- PLAYER_REGEN_DISABLED, which comes just before it, and on a layout outside a fight.
-- Only while our hook sits on the strip's layout: without it a slot move (gold gaining a digit)
-- never reaches watchKeeper, so Friends stays with Daylight UI's own click.
local function cover()
    local b = frames.keeper
    if not b then return end
    local s = styling and rawget(_G, MM.FRIENDS_BUTTON) and frames.strip:IsVisible()
        and Daylight.Minimap.StripHooked(MM.PANEL) and MM.FriendsSlot() or nil
    local l, bottom, w, h
    if s then l, bottom, w, h = rectOf(s) end
    if not l then
        b:Hide()
        b.slot, b.rect = nil, nil
        return
    end
    b.slot, b.rect, b.down = s, { l, bottom, w, h }, nil
    if frames.blocker then frames.blocker:Hide() end
    b:SetFrameStrata(frames.strip:GetFrameStrata())
    b:SetFrameLevel((frames.strip:GetFrameLevel() or 0) + 20)
    b:ClearAllPoints()
    b:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, bottom)
    b:SetSize(w, h)
    b:Show()
end

local function uncover()
    local b = frames.keeper
    if not b or InCombatLockdown() then return end
    b:Hide()
    b.slot, b.rect, b.down = nil, nil, nil
    if frames.blocker then frames.blocker:Hide() end
end

-- After each layout, a hidden strip and a release: a laid button that no longer lies on the
-- friends slot follows it outside the lockdown and stands down inside it.
watchKeeper = function()
    local b = frames.keeper
    if not (b and b.rect) or onFriends(b) then return end
    if InCombatLockdown() then standDown(b) else cover() end
end

-- == On and off ==

local function teardown()
    styling = false
    questRefused = nil
    if paintH then
        Daylight.Release(paintH)
        paintH = nil
    end
    unstyle()
    if mailH then Daylight.Minimap.PaintMail() end
    if buttonH or drawerH then dressButtons() end
    paintZone()
    for _, key in ipairs({ "ring", "shade", "strip" }) do
        local f = frames[key]
        if f then Render.HousingAway(f.housing) end
    end
    showFrames(false)
    ns.Column.Apply()

    -- In a fight the friends button cannot be taken away: it stands down.

    if InCombatLockdown() then watchKeeper() else uncover() end

    -- Each shell back as Daylight UI last asked, then the hold released, so the layout the
    -- release starts decides the box with no cover left on it.

    showShells()
    Daylight.Minimap.Release()
    ns.Shells.Stale("minimap")
end

-- Another plugin holds a path: everything given back, the switch off, the page names both. A
-- quest-list path gives back only the quest-list part: the map stays on and the page names it.
refuse = function(path, scope)
    if scope == "Quests" then
        questRefused = { path = path, by = Daylight.HeldBy("Quests", path) }
        if ns.Workspace and ns.Workspace.Refresh then ns.Workspace.Refresh() end
        return
    end
    refused = path and { path = path, scope = scope or "InfoPanel", by = Daylight.HeldBy(scope or "InfoPanel", path) } or {}
    teardown()
    Daylight.SetOwn("minimap.enabled", false)
    state = "refused"
    if ns.Workspace and ns.Workspace.Refresh then ns.Workspace.Refresh() end
end

-- The quest list held to the map's drawn width again: after a layout, a panel scale, the list's
-- own scale, its box turned on or off or its border changed. In a fight it waits for the fight's end. A rival on
-- the list is asked again only at the next Apply.
fitQuests = function()
    if not styling or not questsWanted() or questRefused then return end
    if InCombatLockdown() then
        pending = true
        return
    end
    local ok, path, scope = Daylight.Minimap.FitQuests(gameMap(), questReach())
    if not ok then refuse(path, scope) end
end
function MM.FitQuests() fitQuests() end

-- The list's own scale (Daylight UI's mover sets it on the list's holder) changes its units.
local hookedHolder = nil
hookQuests = function()
    local holder = Daylight.Minimap.QuestHolder()
    if not holder or hookedHolder == holder then return end
    hookedHolder = holder
    hooksecurefunc(holder, "SetScale", fitQuests)
end

Daylight.Minimap.OnQuests(function() fitQuests() end)

-- The bottom of the strip's drawn border in UIParent units, or nil while no strip shows.
local function stripFoot()
    if styling and MM.Joined() then
        local top = ns.Column.QuestTop()
        if top then return top, true end
    end
    local strip = frames.strip
    if not (styling and strip and strip:IsShown() and strip:GetBottom()) then return nil end
    local _, out = past(border("stripBorder"))
    return (strip:GetBottom() - Geometry.Px(strip, out)) * strip:GetEffectiveScale() / UIParent:GetEffectiveScale()
end

-- After a layout of our slots, laidOut; after an info panel layout, the strip placed again
-- (the meter may dock under the map now), at a fight's end if one lasts.
function onLayout(what)
    if not styling then return end
    if what == "strip" then return laidOut() end
    if InCombatLockdown() then
        pending = true
        return
    end
    afterMove()
end

local function mapShown()
    local mm = gameMap()
    return mm ~= nil and mm:IsVisible() == true
end

ns.Links.Section("minimap", "border", { "mapBorderColor", "mapBorderCustom", "mapBorderAlpha", "mapBorderSize" })
ns.Links.Section("minimap", "shadow", { "shadowColor", "shadowAlpha", "shadowSize" })
ns.Links.Section("minimap", "icons", { "buttonColor" })

-- What each page's Follow global and Reset section cover: the map's own, and the strip's.
MM.SECTIONS = { map = { "border", "shadow", "icons" }, strip = { "stripText", "stripGround", "stripBorder", "stripShadow" } }
ns.Links.Section("minimap", "stripText", { "textColor", "textAlpha", "textSize", "textFont" })
ns.Links.Section("minimap", "stripGround", { "wellColor", "wellAlpha" })
ns.Links.Section("minimap", "stripBorder", { "stripBorderColor", "stripBorderCustom", "stripBorderAlpha", "stripBorderSize" })
ns.Links.Section("minimap", "stripShadow", { "stripShadowColor", "stripShadowAlpha", "stripShadowSize" })

-- The minimap settings' schema, stored as minimap.schema. 1: the settings Global appearance has are
-- PenUltimate UI's to default (Links.Settle). 2: the text's color and size too. 3: the strip's shadow and the
-- buttons' color are apart from the map's shadow and the strip's text, and start as those were. Run at each Apply and before a
-- page writes a setting.
MM.SCHEMA = 3
local APART = { textColor = "buttonColor", shadowColor = "stripShadowColor", shadowAlpha = "stripShadowAlpha", shadowSize = "stripShadowSize" }
local TEXT_KEYS = { textColor = true, textSize = true }

function MM.Migrate(t)
    t = t or ns.Links.Module("minimap")
    if not t then return end
    local v = rawget(t, "schema")
    local had = type(v) == "number" and not secret(v) and v or 0
    if had >= MM.SCHEMA then return ns.Links.Settle("minimap", t) end
    if had < 2 then ns.Links.Settle("minimap", t, true, had >= 1 and TEXT_KEYS or nil) else ns.Links.Settle("minimap", t) end
    for from, to in pairs(APART) do
        local v = rawget(t, from)
        if type(v) == "table" then v = { v[1], v[2], v[3] } end
        if type(v) ~= "nil" then rawset(t, to, v) end
    end
    rawset(t, "schema", MM.SCHEMA)
end

-- Holds and draws while PenUltimate UI and the switch are on; gives everything back otherwise. Waits
-- for the end of a fight.
function MM.Apply()
    MM.Migrate()
    if InCombatLockdown() then
        pending = true
        return
    end
    pending = false
    local available = Daylight.Minimap.Available() and gameMap() ~= nil
    if not (wanted() and available) then
        teardown()
        state = available and "off" or "unavailable"
        return
    end

    -- The box goes first: the hold lays the panel out again.

    -- A new map size is held again in the same hold: Hold gives the old value back and takes
    -- the new one under one handle.

    hideShells()
    questRefused = nil
    local quests = questsWanted()
    local ok, path, scope = true, nil, nil
    if not Daylight.Minimap.Held() or Daylight.Setting("InfoPanel", "map.size") ~= MM.MapSize() then
        ok, path, scope = Daylight.Minimap.Hold(MM.Values(), quests and gameMap() or nil, questReach())
    elseif quests then
        ok, path, scope = Daylight.Minimap.FitQuests(gameMap(), questReach())
    else
        Daylight.Minimap.ReleaseQuests()
    end
    if not ok then
        refuse(path, scope)
        if scope ~= "Quests" then return end
    end
    refused = nil
    hideShells()
    MM.FollowMap()
    build()
    place()
    styling = true
    paintFrames()
    fading = fading or Daylight.Minimap.OnFade(followFade)
    followFade()
    watchHover(frames.strip)
    showFrames(mapShown())
    if not panelAdded then
        panelAdded = Daylight.Minimap.AddPanel(MM.PANEL, frames.strip, MM.SPEC)

        -- Hooked after Daylight UI's own size hook (Broker.lua 334), so a layout that makes its
        -- dividers is followed by ours.

        if panelAdded then
            frames.strip:HookScript("OnSizeChanged", laidOut)
            frames.strip:HookScript("OnHide", watchKeeper)

            -- Daylight UI's text shadow switched on or off.

            if ns.me and ns.me.On then
                ns.me.On("StyleChanged", function()
                    if not styling then return end
                    for _, s in ipairs(MM.Slots()) do Daylight.Minimap.Shadow(s.text) end
                end)
            end
        end
    end
    if panelAdded and not laying then laying = Daylight.Minimap.OnLayout(MM.PANEL, onLayout) end
    if not paintH then paintH = Daylight.Minimap.Paint(painter) end
    zoneHooked = zoneHooked or Daylight.Minimap.OnZone(paintZone)
    restyleAll()
    keeper()
    hookQuests()
    Daylight.Minimap.QuestsClear(stripFoot)
    if hang and quests and not questRefused then Daylight.Minimap.HangQuests() end
    hang = false
    ns.Column.Apply()
    if MM.Joined() then fitQuests() end
    Daylight.Minimap.PlaceQuests()
    state = "on"
    ns.Shells.Stale("minimap")
end

-- The player changed a held path in Daylight UI: theirs stands and the switch reads off.
Daylight.Minimap.OnYield(function()
    Daylight.SetOwn("minimap.enabled", false)
    teardown()
    state = "off"
    if ns.Workspace and ns.Workspace.Refresh then ns.Workspace.Refresh() end
end)

-- The player changed the quest list's matching or width in Daylight UI: theirs stands, the
-- quest-list switch reads off and the map stays on.
Daylight.Minimap.OnQuestsYield(function()
    Daylight.SetOwn("minimap.questList", false)
    if ns.Workspace and ns.Workspace.Refresh then ns.Workspace.Refresh() end
end)

-- Daylight UI's map turned off: everything given back at once, also in a fight; the switch
-- stays on and takes the map again when it comes back.
Daylight.Minimap.OnMapSwitch(function(on)
    if on then
        if wanted() then MM.Apply() end
        return
    end
    teardown()
    state = "unavailable"
    if ns.Workspace and ns.Workspace.Refresh then ns.Workspace.Refresh() end
end)

local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED",
    "PLAYER_ENTERING_WORLD", "UPDATE_PENDING_MAIL" }) do
    events:RegisterEvent(e)
end
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        cover()
    elseif event == "PLAYER_REGEN_ENABLED" then
        uncover()
        if pending then MM.Apply() end
    elseif event == "PLAYER_ENTERING_WORLD" then
        settleMail()
    elseif event == "UPDATE_PENDING_MAIL" then
        mailTold()
    elseif styling then
        place()
        paintFrames()
        restyleAll()
    end
end)

-- Our frames show and hide with the map.
local hookedMap = false
function MM.FollowMap()
    local mm = gameMap()
    if hookedMap or not mm then return end
    hookedMap = true
    mm:HookScript("OnShow", function() if styling then showFrames(true) end end)
    mm:HookScript("OnHide", function() if styling then showFrames(false) end end)
end
MM.FollowMap()

-- == A preview's map ==
--
-- The same frames, texts and dividers on a map and a strip of the Settings Preview's own. They are none of the
-- live ones, so no Apply, layout or give-back reaches them, and nothing of the game's map is held or hidden.

-- The frames ring, shade, strip and mail in frame parent.
function MM.NewSample(parent)
    local f = { own = {}, hidden = {}, keys = {}, slots = {} }
    for _, key in ipairs({ "ring", "shade", "strip" }) do f[key] = newFrame(key, nil, parent) end
    f.mail = newMail(parent)
    return f
end

-- Sets f on frame mm, standing for the map, the strip under frame under. token: the player's class. zone: its zone text. joined: whether
-- the map is one window with the list, as the player has it when left out.
function MM.PaintSample(f, mm, under, token, zone, joined)
    if joined == nil then joined = MM.Joined() end
    placeOn(f, mm, under, joined)
    paintSet(f, token, joined)
    paintMailOn(f.mail, mm, token, zone)
    f.strip:SetAlpha(Daylight.Minimap.PanelOpacity())
end

-- What fs shows, at its full length whatever width it was given.
local function fullWidth(fs)
    return fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth() or 0
end

-- The digit that is widest in fs's font. Daylight UI measures a text with every digit as wide, so a number that
-- changes moves nothing beside it. Found once for each font and size.
local digits = {}
local function wideDigit(fs)
    local file, size = fs:GetFont()
    local key = tostring(file) .. tostring(size)
    if digits[key] then return digits[key] end
    local best, most = "0", -1
    for d = 0, 9 do
        fs:SetText(tostring(d))
        local w = fullWidth(fs)
        if w > most then best, most = tostring(d), w end
    end
    digits[key] = best
    return best
end

local function widthOf(fs, text, digit)

    -- The numbers in an icon's code are its size, not digits that show.

    local out, at = {}, 1
    while at <= #text do
        local from, to = text:find("|[TA].-|[ta]", at)
        out[#out + 1] = text:sub(at, (from or #text + 1) - 1):gsub("%d", digit)
        if not from then break end
        out[#out + 1] = text:sub(from, to)
        at = to + 1
    end
    fs:SetText(table.concat(out))
    return fullWidth(fs)
end

-- The first n of slots, texts of a settings sample, spread on frame parent, wide and high in its units, as Daylight UI
-- spreads a strip's (DataTexts.lua S.Layout): at full length while they fit with least between them, else the ones that
-- save the most dropped to their short form, one at a time; the room left shared evenly. A slot holds text (in its font),
-- words, short and iconW, the room the icon before it takes.
function MM.SpreadSample(slots, n, parent, least, wide, high)
    local sum = 0
    for i = 1, n do
        local s = slots[i]
        local digit = wideDigit(s.text)
        s.iconW = s.iconW or 0
        s.w = widthOf(s.text, uncoded(s.words), digit) + s.iconW
        s.saves = s.w - s.iconW - widthOf(s.text, uncoded(s.short), digit)
        sum = sum + s.w
    end
    while sum + (n - 1) * least > wide do
        local best
        for i = 1, n do
            local s = slots[i]
            if s.saves > (best and best.saves or 0) then best = s end
        end
        if not best then break end
        best.words, best.w, sum, best.saves = best.short, best.w - best.saves, sum - best.saves, 0
    end
    local gap, x = math.max(0, (wide - sum) / n), 0
    local cap = sum > wide and wide / n or math.huge
    for i = 1, n do
        local s = slots[i]
        s.text:SetText(s.words)

        -- No set width for a text that fits: one a pixel wider than it measures would end in dots.

        s.text:SetWidth(s.w > cap and math.max(1, cap - s.iconW) or 0)
        s:ClearAllPoints()
        s:SetPoint("TOPLEFT", parent, "TOPLEFT", x, 0)
        s:SetSize(math.max(1, s.w + gap), high)
        x = x + s.w + gap
        s.ends = x
    end
end

-- The texts ({ { long, short }, ... }) on f's strip in our look.
function MM.DressSample(f, texts, least, wide, high)
    local warnings = Daylight.Minimap.Warnings()
    for i, t in ipairs(texts) do
        local s = f.slots[i]
        if not s then
            s = CreateFrame("Frame", nil, f.strip)
            s.text = Render.Text(s, "GameFontHighlightSmall")
            s.text:SetWordWrap(false)
            s.text:SetPoint("CENTER", s, "CENTER", 0, 0)
            f.slots[i] = s
        end
        local key, px = get("textFont") or Style.MINIMAP.font, num("textSize", 12)
        Render.Font(s.text, key, px)
        Daylight.Minimap.Shadow(s.text)
        Render.TextColor(s.text, rgb("textColor", Style.MINIMAP.text), num("textAlpha", 1))
        s.text:SetJustifyH("CENTER")
        s.words, s.short = uncoded(t[1], warnings), uncoded(t[2], warnings)
    end
    MM.SpreadSample(f.slots, #texts, f.strip, least, wide, high)
    dividersOn(f.strip, f.own, f.hidden)
end

-- For tests: our slot text styling and the cover's state.
function MM.Styling() return styling end
function MM.Covering() return covering end
