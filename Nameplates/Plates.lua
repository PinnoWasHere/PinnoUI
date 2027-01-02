-- PenUltimate UI's enemy nameplates (Study 040-A C and D, 040-R2 I Split Identity;
-- docs/tasks/p2-plates.yaml, whose design note, fix pass 1 design and redesign this file follows).
--
-- Daylight UI draws every nameplate. PenUltimate UI paints after each of its paints through the public
-- me.Paint("nameplate") and claims nothing, so Daylight UI keeps painting every plate the same
-- way, friendly players included. On an eligible plate PenUltimate UI adds its own body, face, rail
-- and crest, and holds at alpha 0 the Daylight UI pieces they replace: the border, the target
-- outline, the health fill and its class layers, the fill's back, the name, the level and the
-- dragon. A held piece gets back the alpha it had.
--
-- PenUltimate UI looks at a plate again whenever Daylight UI does: after its paint, its eligibility
-- recheck (Plate.UpdateFriendly), every layout (Plate.Layout), the target flag
-- (Plate.UpdateTarget), the rank mark (Plate.UpdateDragon) and the name's placement
-- (Plate.PlaceSpots). Each time the plate is decided again: drawn whole when eligible, undone
-- when not. It registers no event of its own and runs nothing per frame.
--
-- A skin belongs to one lifecycle of its plate, from a unit to FrameRemoved. A refusal stops
-- drawing for the rest of the lifecycle but never stops cleanup: every route first undoes what
-- a refused skin, or one from an earlier lifecycle, still has on the plate, once Daylight UI's
-- own test finds the plate usable. No region the client refuses is ever called. An undo that
-- meets a refused frame of PenUltimate UI's hides the regions under it instead, so the art leaves the
-- plate at once.
--
-- A plate hangs off the game's nameplate, a restricted region: the client refuses to measure it
-- or anything anchored to it (GetPoint included, seen in game). PenUltimate UI never asks. The bar's
-- box and the name's place are worked out from what Daylight UI computed (Daylight.Plates.BarBox,
-- NameSpot, NameGap), and every size is converted with one unit taken from the bar holder. The
-- only reads left are ones Daylight UI's own nameplate code makes on the same kind of region:
-- the bar holder's height and effective scale, a housing frame's effective scale, and the font
-- of the name and guild line (docs/reference/internals.md, "Nameplates").

local _, ns = ...
if not ns.ready then return end

local Daylight, Render, Style, Media, Geometry, Construct = ns.Daylight, ns.Render, ns.Style, ns.Media, ns.Geometry,
    ns.Construct
local S = Style.PLATES
local DP = Daylight.Plates

local Plates = {}
ns.Plates = Plates

local states = setmetatable({}, { __mode = "k" })    -- Daylight UI plate -> its skin, kept with the frame
local seen = setmetatable({}, { __mode = "k" })      -- Daylight UI plate -> its parts, while painting
local barred = setmetatable({}, { __mode = "k" })    -- Daylight UI plate -> the unit whose lifecycle refused a skin
local byRegion = setmetatable({}, { __mode = "k" })  -- Daylight UI region PenUltimate UI hooks or holds -> skin
local handles = {}
local live = false       -- the paint is running
local hooked = {}        -- Daylight UI Plate function -> hooked after it
local skinHooks = false  -- UpdateFriendly, Layout and UpdateTarget are hooked: a skin may draw
local railHooks = false  -- UpdateDragon and PlaceSpots are hooked: the rail may draw
local claimed            -- another painter claims name, level or dragon (nil: unknown)
local healthClaimed      -- another painter claims healthFill or healthBack (nil: unknown)
local watching = false   -- Daylight.OnPluginsChanged is registered (for the session)

-- The textures on Daylight UI's health bar (Render.PlatePieces).
local TEX = { "well", "face", "tap", "veil", "hatch", "ghost" }

-- Levels under the bar's: the rail's frame, and the body's bloom and shadow (levels).
local RAIL_DEPTH, BODY_UNDER = 2, -3
Plates.RAIL_DEPTH, Plates.BODY_UNDER = RAIL_DEPTH, BODY_UNDER

-- Counters for the frame budget test: paints received and skins drawn.
Plates.Stats = { paints = 0, draws = 0 }

local function secret(v)
    local f = rawget(_G, "issecretvalue")
    return f ~= nil and f(v) == true
end

-- A game function's first answer, or nil when it is missing, errors or is secret.
local function ask(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, v = Daylight.Guarded(f, ...)
    if not ok or secret(v) then return nil end
    return v
end

-- A plain number, or nil for a secret or anything else.
local function number(v)
    if secret(v) or type(v) ~= "number" then return nil end
    return v
end

-- == Settings ==
--
-- The targeted plate and every other plate each have their own set of every plate setting but
-- the switch (owner, 2026-12-16): plates.target.<key> and plates.other.<key>. A set's key the
-- player never set reads the flat plates.<key>, so values saved before the sets seed both, and
-- the page writes only into a set. A key a set marks to follow Global appearance (Links.lua, the set's
-- links are plates.<set>) reads the global value ahead of the flat one.

function Plates.Defaults() return ns.DEFAULTS.plates end

Plates.SETS = { "target", "other" }

-- The default of key in set: the set's own (S.target), else the one both share.
function Plates.Default(key, set)
    local own = set == "target" and S.target[key]
    if own then return own end
    return Plates.Defaults()[key]
end

local FOLLOW_KEY, STAGE, NONE = ns.Links.FOLLOW_KEY, {}, {}
-- The settings that follow the global one on a set the player never linked, with the empty set they are read from.
local ALWAYS = { wellColor = NONE }
for _, set in ipairs(Plates.SETS) do
    STAGE[set] = ns.Links.Stage("plates." .. set)
    ns.Links.Section("plates." .. set, "health", { "wellColor", "wellAlpha" })
    ns.Links.Section("plates." .. set, "text", { "nameColor", "nameAlpha", "nameSize", "levelColor", "levelAlpha", "levelSize" })
    ns.Links.REDRAW["plates." .. set] = function(k)
        local all = ns.mod and ns.mod.db.plates
        local own = type(all) == "table" and rawget(all, set) or NONE
        if not ns.Links.Follows("plates." .. set, own, k) then return false end
        Plates.Repaint()
        return true
    end
end

-- The global value key of set's own table t follows, or nil.
function Plates.Linked(t, key, set)
    if not ALWAYS[key] and type(rawget(t, FOLLOW_KEY)) == "nil" then return nil end
    return STAGE[set](t, key)
end

-- The settings ns.Get reads: the profile's, or the defaults before the module is on.
local function settings()
    local db = ns.mod and ns.mod.db or ns.DEFAULTS
    return type(db) == "table" and db or nil
end

-- Whether the player picked a well color for both sets, before there were sets.
function Plates.OwnWell()
    local db = settings()
    local all = db and db.plates
    local v, d = type(all) == "table" and rawget(all, "wellColor"), Plates.Defaults().wellColor
    return type(v) == "table" and not ns.Layout.Alike(v, d)
end

-- A setting of set ("target" or "other"; "other" when left out), its seed or default while unset.
-- Plain table reads, as ns.Get makes them, so a read builds nothing. While a set's levelSource is
-- unset, a level color the player picked is its source (D13).
local opt
local function pickedLevel(set)
    local c, d = opt("levelColor", set), ns.Palette.Of(Plates.Defaults().levelColor)
    return type(c) == "table" and not (c[1] == d[1] and c[2] == d[2] and c[3] == d[3])
end

opt = function(key, set)
    local v
    local db = ns.mod and ns.mod.db or ns.DEFAULTS      -- as settings() has it: a plate reads some hundred of these a draw
    local all = type(db) == "table" and db.plates
    if type(all) == "table" then
        if key ~= "enabled" then
            local own = rawget(all, set or "other") or ALWAYS[key]
            if type(own) == "table" then
                v = rawget(own, key)
                if v == nil then v = Plates.Linked(own, key, set or "other") end
            end
        end
        if v == nil then
            v = all[key]
            if set == "target" and S.target[key] and v == Plates.Defaults()[key] then v = nil end
            if key == "levelSource" and (v == nil or v == Plates.Defaults()[key]) and pickedLevel(set) then return "custom" end
        end
    end
    if v == nil then return ns.Palette.Of(Plates.Default(key, set)) end
    if type(v) == "table" then return ns.Palette.Read(v, Plates.Default(key, set)) end
    return v
end
Plates.Opt = opt

-- The set plate frame p draws with now.
local function setOf(p) return DP.IsTarget(p) and "target" or "other" end
Plates.SetOf = setOf

-- Both switches on. The paint is registered even before Daylight UI's Nameplates module loads
-- (Daylight UI starts a painter asked for early once the kind opens, API.lua:471-475, 712); every
-- internal is checked again on each paint.
function Plates.On() return ns.ModuleOn("plates") end

local function running() return live and Plates.On() end

-- Whether skin s's pieces are still PenUltimate UI's to hold: a preview's (s.fix) always, a live plate's
-- while the paint runs.
local function ours(s) return s.fix ~= nil or running() end

-- == The unit ==

-- The game function called name for skin s: a preview's fixture answers in the game's place (s.fix).
local function api(s, name)
    if s.fix then return s.fix[name] end
    return rawget(_G, name)
end

-- Skin s's unit's pair { light, dark }: a player's class, or its hidden class's color at both
-- ends, else its reaction's: neutral for a plain reaction of 4, hostile otherwise. The hidden pair
-- is kept for the lifecycle (begin), so a repaint finds the same color and the lines stay as drawn.
local function pairOf(s)
    local unit = s.unit
    s.token = nil
    if ask(api(s, "UnitIsPlayer"), unit) == true then
        local f = api(s, "UnitClass")
        if type(f) == "function" then
            local ok, _, token = Daylight.Guarded(f, unit)
            if ok and not secret(token) and type(token) == "string" then
                local c = Style.R1Class(token)
                if c then
                    s.token = token
                    return c
                end
            elseif ok and secret(token) and not s.fix then
                local hid = not s.hidden and Daylight.HiddenClass(unit)
                if hid then s.hidden = { Style.ClassStart(hid), hid } end
                if s.hidden then return s.hidden end
            end
        end
    end
    local R = Style.COMIC.reactions
    if ask(api(s, "UnitReaction"), unit, "player") == 4 then return R.NEUTRAL end
    return R.HOSTILE
end

local function answer(name, unit, s)
    local ok, v = Daylight.Guarded(api(s, name), unit)
    if ok then return v end
end

-- "elite", "rare", "rareElite" or "boss", or nil for a normal unit or a secret answer.
local function rankOf(s) return Style.RankOf(s.unit, answer, s) end

-- The unit test of eligibility, positive and closed: a plain attackable unit in Daylight UI's
-- hostile or neutral reaction band (4 or less, Style.ReactionColor; neutral by the owner's
-- ruling of 2026-12-16), plainly not a minion, and not a player the game calls a friend. Any secret, missing or erroring answer fails, UnitIsPlayer's too; its
-- false or nil (the pin's NPC answer) is an NPC.
local function hostile(unit)
    if type(unit) ~= "string" or secret(unit) then return false end
    if ask(UnitCanAttack, "player", unit) ~= true then return false end
    local r = ask(UnitReaction, unit, "player")
    if type(r) ~= "number" or r > 4 then return false end
    if ask(UnitIsMinion, unit) ~= false then return false end
    local ok, player = Daylight.Guarded(UnitIsPlayer, unit)
    if not ok or secret(player) then return false end
    if player == true and ask(UnitIsFriend, "player", unit) ~= false then return false end
    return true
end

-- == Refusals ==

-- Whether the client refuses region r (IsForbidden, the one method it still answers on a
-- refused region). A refused region is never called.
local function refused(r)
    local f = r and r.IsForbidden
    if type(f) ~= "function" then return false end
    local ok, no = Daylight.Guarded(f, r)
    return not ok or no == true
end

-- The same for a region PenUltimate UI made, whose IsForbidden is always there.
local function refusedOwn(r) return r:IsForbidden() == true end

-- r[method](r, ...) unless the client refuses r: true when it ran to its end.
local function safely(r, method, ...)
    if refused(r) then return false end
    return Daylight.Run(r[method], r, ...) == true
end

-- == Held alphas ==

-- A held alpha is the value the region gave: a plain number, or a secret kept as is in
-- s.veiled and handed back to SetAlpha, never compared or measured.
local SECRET = {}

local function record(s, r, a)
    if secret(a) then
        s.held[r], s.veiled[r] = SECRET, a
    else
        s.held[r], s.veiled[r] = number(a) or 1, nil
    end
end

local function recorded(s, r)
    local a = s.held[r]
    if a == SECRET then return s.veiled[r] end
    return a
end

-- Sets r's alpha unless the client refuses r; the guard is reset on every exit.
local function write(s, r, a)
    s.writing = true
    local ok = safely(r, "SetAlpha", a)
    s.writing = false
    return ok
end

-- A texture painted with a gradient draws at its colors' own alpha, whatever SetAlpha says, so a held one has its
-- gradient taken off too and gets it back on release. gradients: texture -> { on (its last paint was one), off (taken
-- off by a hold), way, lo, hi }.
local gradients = setmetatable({}, { __mode = "k" })

-- Color c ({ r, g, b, a } by name or by place, any part secret), by place, into out.
local function copyColor(out, c)
    if type(c.r) ~= "nil" then
        out[1], out[2], out[3], out[4] = c.r, c.g, c.b, c.a
    else
        out[1], out[2], out[3], out[4] = c[1], c[2], c[3], c[4]
    end
    if type(out[4]) == "nil" then out[4] = 1 end
end

local function noteGradient(r, way, lo, hi)
    local g = gradients[r]
    if not g then
        g = { lo = {}, hi = {} }
        gradients[r] = g
    end
    g.on, g.off, g.way = true, false, way
    copyColor(g.lo, lo)
    copyColor(g.hi, hi)
end

local function dropGradient(r)
    local g = gradients[r]
    if g then g.on, g.off = false, false end
end

-- Puts held region r out of sight.
local function blank(s, r)
    if not write(s, r, 0) then return false end
    local g = gradients[r]
    if not (g and g.on) then return true end
    local w = Style.TINT_WHITE
    s.writing = true
    g.off = safely(r, "SetVertexColor", w[1], w[2], w[3], 0)
    s.writing = false
    return g.off
end

-- Gives region r back the gradient a hold took off.
local function regrade(s, r)
    local g = gradients[r]
    if not (g and g.off) then return true end
    local lo, hi, w = g.lo, g.hi, Style.TINT_WHITE
    s.writing = true
    local ok = safely(r, "SetVertexColor", w[1], w[2], w[3], 1)
        and safely(r, "SetGradient", g.way, CreateColor(lo[1], lo[2], lo[3], lo[4]), CreateColor(hi[1], hi[2], hi[3], hi[4]))
    s.writing = false
    if ok then g.off = false end
    return ok
end

-- Holds Daylight UI region r at alpha 0, keeping the alpha it had. A region the client refuses,
-- or a write that fails, marks the skin refused.
local function hold(s, r)
    if not r or s.held[r] ~= nil then return end
    if refused(r) then
        s.refused = true
        return
    end
    local ok, a = Daylight.Guarded(r.GetAlpha, r)
    if not ok then
        s.refused = true
        return
    end
    record(s, r, a)
    byRegion[r] = s
    if not blank(s, r) then s.refused = true end
end

-- Gives region r back the alpha it had, or the last one someone else gave it while held. The
-- record is dropped only once the write succeeds; a failed one marks the skin refused. True
-- when nothing of r is held any more.
local function let(s, r)
    if not r or s.held[r] == nil then return true end
    if regrade(s, r) and write(s, r, recorded(s, r)) then
        s.held[r], s.veiled[r] = nil, nil
        return true
    end
    s.refused = true
    return false
end

-- Someone else set a held region's alpha. While the skin is drawn the value is kept for release
-- and the region held at 0 again; otherwise the hold is over and the new value stands.
local function onAlpha(r, a)
    local s = byRegion[r]
    if not s or s.writing or s.held[r] == nil then return end
    if s.on and not s.refused and ours(s) then
        record(s, r, a)
        if not write(s, r, 0) then s.refused = true end
    else
        regrade(s, r)
        s.held[r], s.veiled[r] = nil, nil
    end
end

-- Someone else painted a held texture's color. A texture has one alpha, which its color's alpha
-- writes too, so the paint showed it again: the alpha the paint gave (a) is kept for release and
-- the texture held at 0 again, as onAlpha does.
local function repaint(r, a)
    local s = byRegion[r]
    if not s or s.writing or s.held[r] == nil then return end
    if s.on and not s.refused and ours(s) then
        record(s, r, a)
        if not blank(s, r) then s.refused = true end
    else
        s.held[r], s.veiled[r] = nil, nil
    end
end

-- An alpha a paint was given, 1 when it gave none, as the client reads it.
local function given(a)
    if type(a) == "nil" then return 1 end
    return a
end

-- SetVertexColor and SetColorTexture (r, g, b, a).
local function onColor(r, _, _, _, a)
    local s = byRegion[r]
    if s and s.writing then return end
    dropGradient(r)
    repaint(r, given(a))
end

-- SetTextColor (r, g, b, a): the color's alpha is the text's own, and none given leaves it.
local function onInk(r, _, _, _, a)
    if type(a) ~= "nil" then repaint(r, a) end
end

-- SetGradient (orientation, min color, max color): the min color's alpha.
local function onGradient(r, way, lo, hi)
    local s = byRegion[r]
    if s and s.writing then return end
    local a
    if type(lo) == "table" then a = lo.a end
    if type(lo) == "table" and type(hi) == "table" then noteGradient(r, way, lo, hi) end
    repaint(r, given(a))
end

-- SetVertexColorFromBoolean (flag, color if true, color if false) and SetAlphaFromBoolean (flag,
-- alpha if true, alpha if false): the client picked one by a flag that may be secret. Two equal
-- plain choices give that alpha; otherwise the alpha is read back, maybe secret.
local function choice(c)
    if type(c) == "table" then c = c.a end
    if secret(c) then return nil end
    return type(c) == "number" and c or 1
end

local function onChoice(r, _, t, f)
    local s = byRegion[r]
    if not s or s.held[r] == nil or s.writing then return end
    local a, b = choice(t), choice(f)
    if a and a == b then return repaint(r, a) end
    if refused(r) then
        s.refused = true
        return
    end
    local ok, v = Daylight.Guarded(r.GetAlpha, r)
    if not ok then v = 1 end
    repaint(r, v)
end

-- Daylight UI colored the bar (r, g, b, a): its fill's color, and so its alpha, came with it.
local function onBarColor(bar, _, _, _, a)
    local s = byRegion[bar]
    if s and s.fill then
        dropGradient(s.fill)
        repaint(s.fill, given(a))
    end
end

-- The writes of a texture's alpha besides SetAlpha. The first two are how Daylight UI colors its
-- fill, back and class layers; the rest are followed where the client has them.
local PAINTS = { SetVertexColor = onColor, SetGradient = onGradient }
local PAINTS_MAYBE = { SetVertexColorFromBoolean = onChoice, SetAlphaFromBoolean = onChoice,
    SetColorTexture = onColor }

-- Follows every write of texture r's alpha for skin s. True when its SetAlpha and every paint in
-- PAINTS are hooked: only then may r be held.
local function follow(s, r)
    if not r or refused(r) then return false end
    byRegion[r] = s
    if DP.HookText(r, "SetAlpha", onAlpha) ~= true then return false end
    for m, f in pairs(PAINTS) do
        if DP.HookText(r, m, f) ~= true then return false end
    end
    for m, f in pairs(PAINTS_MAYBE) do
        if type(r[m]) == "function" then DP.HookText(r, m, f) end
    end
    return true
end

-- == Held shown state ==

-- Daylight UI's threat pulse light plays an alpha animation, which sets its alpha while it runs,
-- so it is held hidden instead: the shown state it had is kept in s.shown and given back on
-- release. Its Show, Hide and SetShown are followed, as onAlpha follows SetAlpha.

local function hide(s, r)
    s.writing = true
    local ok = safely(r, "Hide")
    s.writing = false
    return ok
end

local function holdShown(s, r)
    if not r or s.shown[r] ~= nil then return end
    if refused(r) then
        s.refused = true
        return
    end
    local ok, v = Daylight.Guarded(r.IsShown, r)
    if not ok then
        s.refused = true
        return
    end
    s.shown[r] = v == true
    byRegion[r] = s
    if not hide(s, r) then s.refused = true end
end

local function letShown(s, r)
    if not r or s.shown[r] == nil then return true end
    s.writing = true
    local ok = safely(r, "SetShown", s.shown[r])
    s.writing = false
    if ok then
        s.shown[r] = nil
        return true
    end
    s.refused = true
    return false
end

-- Gives Daylight UI's texture r on the bar back whole.
local function upright(s, r)
    if refused(r) or not Render.PlateCut(s.tex, r, false) then return false end
    s.leans[r] = nil
    return true
end

-- Daylight UI put a mask on r: the cut comes off, so its next one has room. The next draw cuts r again.
local function onMask(r, mk)
    local s = byRegion[r]
    if not (s and s.leans[r]) or Render.PlateCuts(s.tex, mk) then return end
    if not upright(s, r) then s.refused = true end
end

-- Cuts Daylight UI's texture r on the bar to the body's leaning ends (Render.PlateCut). One whose masks cannot be
-- followed stays whole. True when the masks on r changed.
local function lean(s, r, reverse)
    if refused(r) then
        s.refused = true
        return
    end
    if not DP.HookText(r, "AddMaskTexture", onMask) then return end
    s.leans[r] = true
    local n = r:GetNumMaskTextures()
    if not Render.PlateCut(s.tex, r, true, reverse) then s.refused = true end
    return r:GetNumMaskTextures() ~= n
end

-- Someone else showed or hid a held region: kept for release and hidden again while the skin
-- is drawn; otherwise the hold is over and the new state stands.
local function onShown(r, v)
    local s = byRegion[r]
    if not s or s.writing or s.shown[r] == nil then return end
    if s.on and not s.refused and ours(s) then
        s.shown[r] = v == true
        if v and not hide(s, r) then s.refused = true end
    else
        s.shown[r] = nil
    end
end

local function onShow(r) onShown(r, true) end
local function onHide(r) onShown(r, false) end
local function onSetShown(r, v) onShown(r, v and true or false) end

-- The cast bar's part (PlateCast.lua) holds and follows Daylight UI's pieces the same way.
Plates.Hold, Plates.Let, Plates.Refused = hold, let, refused
function Plates.Follow(s, r)
    byRegion[r] = s
    return DP.HookText(r, "SetAlpha", onAlpha)
end

-- == A plate's skin ==

local layoutRail, guard, begin, relayout, undo, fitStack
local stackRun = 0  -- counts the settings' changes, after which each plate's stacking box is fitted again

-- The combo row follows a plate PenUltimate UI drew or gave back (Combo.lua, "On the nameplate").
local function seenBy(s)
    if s.fix then return end
    local C = ns.Combo
    if C and C.PlateSeen then Daylight.Run(C.PlateSeen, s.p) end
end

local function onText(fs)
    local s = byRegion[fs]
    if not (s and s.on) or s.fix or s.refused or not running() then return end
    guard(s.p, relayout, s)
end

-- One hidden string that measures plain names, on a frame of PenUltimate UI's own under UIParent: a plate
-- hangs off the game's nameplate, a restricted region, so nothing on it is measured. Secret ones have their own (Render.SecretWidth).
local measure
local function measurer()
    if not measure then
        local f = CreateFrame("Frame", nil, UIParent)
        f:Hide()
        measure = Render.Text(f)
        measure:SetWordWrap(false)
    end
    return measure
end

-- A plain text's width in px at size px, remembered in slot c until text, size or scale change.
local function measured(c, key, px, text)
    if secret(text) or type(text) ~= "string" then return nil end
    local m = measurer()
    local u = Geometry.Px(m, 1)
    if c.text == text and c.px == px and c.unit == u then return c.w end
    local w = Render.TextWidth(m, key, px, "", text)
    c.text, c.px, c.unit, c.w = text, px, u, w
    return w
end

local function newText(parent)
    local fs = Render.Text(parent)
    fs:SetWordWrap(false)
    fs:Hide()
    return fs
end

-- Every Daylight UI region making a skin calls answers: the bar, its fill and back, the name,
-- level, dragon and guild line, and the pieces (Daylight.Plates.Pieces) PenUltimate UI hangs from or
-- hooks, the class layers included. A hook is installed once, here, so a region refused now
-- bars the lifecycle and the next one tries again.
local PARTS = { "health", "healthFill", "healthBack", "name", "level", "dragon", "guild" }
local MADE_ON = { "hp", "holder", "shell", "outline" }

local function makeable(parts, pieces)
    for _, key in ipairs(PARTS) do if refused(parts[key]) then return false end end
    for _, key in ipairs(MADE_ON) do if refused(pieces[key]) then return false end end
    local copies, subCopies, classes = pieces.copies, pieces.subCopies, pieces.classes
    if copies then for _, fs in pairs(copies) do if refused(fs) then return false end end end
    if subCopies then for _, fs in pairs(subCopies) do if refused(fs) then return false end end end
    if classes then for _, t in pairs(classes) do if refused(t) then return false end end end
    return true
end

-- == The shade of damage over time ==
--
-- Daylight UI's shade over the health the player's damage over time will still take has square ends unless its own bar
-- leans. It is held, and PenUltimate UI draws one from the same bar's fill in the same color, its ends leaning as the
-- printed fill's end does (Render.PlateShade).

local function shadeShown(s)
    local sh = s.shade
    ns.Passage.Frame(sh.shade.frame, sh.veil:IsShown() == true)
end

local function onShade(veil)
    local s = byRegion[veil]
    if s and s.on and not s.refused then shadeShown(s) end
end

local function onShadeColor(bar, r, g, b, a)
    local s = byRegion[bar]
    if not s then return end
    repaint(s.shade.fill, given(a))
    if not refusedOwn(s.shade.shade.frame) then Render.PlateShadeColor(s.shade.shade, r, g, b, given(a)) end
end

local function shadeOf(s, p)
    local sh = DP.DotShade(p)
    if not sh or refused(sh.veil) or refused(sh.bar) then return nil end
    for _, r in ipairs({ sh.fill, sh.wedge, sh.edge }) do if not follow(s, r) then return nil end end
    if not (DP.HookText(sh.bar, "SetStatusBarColor", onShadeColor) and DP.HookText(sh.veil, "Show", onShade)
        and DP.HookText(sh.veil, "Hide", onShade) and DP.HookText(sh.veil, "SetShown", onShade)) then return nil end
    sh.shade = Render.PlateShade(s.tex, sh.bar)
    local c = DP.DotTint()
    if c then Render.PlateShadeColor(sh.shade, c[1], c[2], c[3], c[4] or 1) end
    byRegion[sh.veil], byRegion[sh.bar] = s, s
    return sh
end

local function drawShade(s, h, reverse)
    local sh = s.shade
    if not sh then return end
    if s.held[sh.edge] == nil then
        hold(s, sh.fill)
        hold(s, sh.wedge)
        hold(s, sh.edge)
        if s.refused then return end
    end
    Render.PlateShadePaint(s.tex, sh.shade, h, reverse, S.shadeLine)
    shadeShown(s)
end

-- == Heals on their way and a shield ==
--
-- Daylight UI's two bars past the health fill have upright ends. Each fill is held, and PenUltimate UI draws the same band with
-- leaning ends (Render.PlateBand).

local function bandsOf(s, p)
    local list = DP.Bands(p)
    for _, b in ipairs(list) do
        if refused(b.bar) or not follow(s, b.fill) then return {} end
    end
    for _, b in ipairs(list) do b.band = Render.PlateBand(s.tex, b.bar) end
    return list
end

local function drawBands(s, reverse)
    local list, cut = s.bands, s.tex.endCut
    local first = list[1]
    if not first or s.held[first.fill] ~= nil and list.cut == cut and list.unit == s.u and list.reverse == reverse then return end
    list.cut, list.unit, list.reverse = cut, s.u, reverse
    for _, b in ipairs(list) do
        if s.held[b.fill] == nil then
            hold(s, b.fill)
            if s.refused then return end
            ns.Passage.Frame(b.band.frame, true)
        end
        Render.PlateBandPaint(s.tex, b.band, reverse, s.u)
    end
end

-- The skin of Daylight UI plate p, made on its first eligible paint and kept with the plate.
-- Every table a draw fills is made here once. Every frame of PenUltimate UI's on the plate is a
-- child of one root, so hiding the root hides them all. A refused region bars the lifecycle
-- (barred), so the skin is not tried again until the unit leaves.
local function build(p, parts, unit, fix)
    local pieces = {}
    if not DP.Pieces(p, pieces) then return nil end
    local bar, name, level, dragon = parts.health, parts.name, parts.level, parts.dragon
    if not makeable(parts, pieces) then
        barred[p] = unit
        return nil
    end
    if not (bar and bar.GetStatusBarTexture and parts.healthFill) then return nil end
    local hp = pieces.hp
    local s = { p = p, unit = unit, fix = fix, pieces = pieces, bar = bar, name = name, level = level, dragon = dragon,
        guild = parts.guild, held = {}, veiled = {}, shown = {}, leans = {}, legible = {}, fontKey = {}, fontPx = {}, fontUnit = {},
        nameWidth = {}, fontStyle = { outline = "", shadow = true, unit = 1 },
        bodySpec = { w = 0, h = 0, scale = 1, cut = 0, side = "right", lean = "bottom", tail = { lean = "top" },
            border = {}, glow = { spread = 0 }, shadow = { spread = 0, x = 0, y = -S.shadow.y },
            comic = {} },
        keyline = { color = Style.COMIC.keyline.color, alpha = 0, size = 0 },
        levelSpec = { scale = 1, cut = 0, lean = "bottom", well = {}, border = {}, comic = {} },
        railSpec = { scale = 1, cut = 0, side = "right", lean = "bottom", well = {}, border = {}, comic = {} },
        comic = { tone = {}, shine = {}, slant = {}, fade = { rows = S.fade.rows } },
        bodyAt = {}, railBox = {}, crestLook = {}, crestInk = {},
        railGeo = { w = 0, h = 0, side = "right" },
        paintSpec = { top = 0, well = {}, face = {} },
        hatchSpec = {}, ghostSpec = {}, questPair = {}, set = setOf(p) }
    s.root = CreateFrame("Frame", nil, hp)
    s.root:SetAllPoints(hp)
    s.root:EnableMouse(false)
    s.root:Hide()
    s.body = CreateFrame("Frame", nil, s.root)
    s.body:SetAllPoints(bar)
    s.body:EnableMouse(false)
    s.tex = Render.PlatePieces(bar, s.body)

    -- The white line round the whole plate (outline), under all of it and faded by itself.

    s.line = CreateFrame("Frame", nil, s.root)
    s.line:SetAllPoints(bar)
    s.line:EnableMouse(false)
    s.line:Hide()
    s.housing = Render.Housing(s.body, { id = "plateBody", under = BODY_UNDER })

    -- The ghost's helper: a hidden bar on the health bar's box that keeps the health from before
    -- a drop (the ghost section below).

    s.ghostBar = Render.CarrierBar(s.root)
    s.ghostBar:SetAllPoints(bar)
    s.ghostBar:SetAlpha(0)
    s.ghost = { fresh = true }
    s.sized = {}    -- { unit, w, h }: the bar's size on screen at the last layout (onLaid)
    s.levelBox = CreateFrame("Frame", nil, s.root)
    s.levelBox:EnableMouse(false)
    s.levelHousing = Render.Housing(s.levelBox, { id = "plateLevel" })
    s.rail = CreateFrame("Frame", nil, s.root)
    s.rail:EnableMouse(false)
    s.railHousing = Render.Housing(s.rail, { id = "plateRail" })
    s.crestBox = Render.Cell(s.rail, "ARTWORK", 0)
    s.round = Render.Round(s.line, s.body, s.rail)
    s.housings = { s.housing, s.levelHousing, s.railHousing }
    s.words = CreateFrame("Frame", nil, s.root)
    s.words:SetAllPoints(hp)
    s.words:EnableMouse(false)
    s.nameText = newText(s.words)
    s.levelText = newText(s.words)
    s.crest = Render.TintedIcon(s.words)
    s.skull = Render.TintedIcon(s.words)

    -- The rail needs every hook: without one, Daylight UI could change or show a piece the rail
    -- stands in for or hides, so the plate keeps its own name, level, dragon and guild line.
    -- Daylight UI writes the guild line's alpha for its class copies (Plate.lua:1679).

    local guild = parts.guild
    s.hooked = name ~= nil and DP.HookText(name, "SetText", onText) == true
        and DP.HookText(name, "SetAlpha", onAlpha) == true
        and (level == nil or (DP.HookText(level, "SetText", onText) == true
            and DP.HookText(level, "SetAlpha", onAlpha) == true))
        and (dragon == nil or follow(s, dragon))
        and (guild == nil or DP.HookText(guild, "SetAlpha", onAlpha) == true)
    for _, fs in ipairs({ name or false, level or false, guild or false }) do
        if fs then DP.HookText(fs, "SetTextColor", onInk) end
    end
    if name then byRegion[name] = s end
    if level then byRegion[level] = s end
    if dragon then byRegion[dragon] = s end
    if guild then byRegion[guild] = s end

    -- Daylight UI writes the outline's alpha with its friendly hurt bar (Plate.UpdateHurtBar):
    -- the outline is held only with that write followed.

    local outline = pieces.outline
    s.outlineHooked = outline ~= nil and DP.HookText(outline, "SetAlpha", onAlpha) == true
    if s.outlineHooked then byRegion[outline] = s end

    -- Daylight UI's own layers under the body: the fill and its class layers under the face, the
    -- back under the well. Each is held only with every write of its alpha followed.

    s.fill, s.back = parts.healthFill, parts.healthBack
    byRegion[bar] = s
    s.fillHooked = follow(s, s.fill) and DP.HookText(bar, "SetStatusBarColor", onBarColor) == true
    s.backHooked = follow(s, s.back)
    s.classes = pieces.classes
    s.classesHooked = true
    if s.classes then
        for _, t in pairs(s.classes) do
            if not follow(s, t) then s.classesHooked = false end
        end
    end

    -- What Daylight UI painted before the hooks were on.

    local lo, hi = DP.FillColors(s.fill)
    if lo and not (lo[1] == hi[1] and lo[2] == hi[2] and lo[3] == hi[3]) then noteGradient(s.fill, DP.GradientWay(), lo, hi) end
    for token, t in pairs(s.classes or {}) do
        lo, hi = DP.LayerColors(token)
        if lo then noteGradient(t, DP.GradientWay(), lo, hi) end
    end
    s.shade = shadeOf(s, p)
    s.bands = bandsOf(s, p)
    return s
end

local function stateOf(p, parts, unit)
    states[p] = states[p] or build(p, parts, unit)
    return states[p]
end

-- Daylight UI's threat glow ring and pulse light, followed so they can be held: the ring always, for it is
-- square (threatGlow), the light while the set's Threat look leaves it out. Each ring texture has every write of its alpha
-- followed, the light its Show, Hide and SetShown. Made on the first draw that may need them, once Daylight
-- UI's threat colors are on; a piece the client refuses marks the skin refused.
local function threatHooks(s)
    s.threatHooked = true
    local ring, light = s.pieces.ring, s.pieces.light
    if ring then for _, t in pairs(ring) do if refused(t) then s.refused = true end end end
    if refused(light) then s.refused = true end
    if s.refused then return end
    s.ring, s.light = ring, light
    s.ringHooked = ring ~= nil
    if ring then
        for _, t in pairs(ring) do
            if not follow(s, t) then s.ringHooked = false end
        end
    end
    s.lightHooked = light ~= nil and DP.HookText(light, "Show", onShow) == true
        and DP.HookText(light, "Hide", onHide) == true and DP.HookText(light, "SetShown", onSetShown) == true
    if light then byRegion[light] = s end
end

-- The threat glow in color c (nil: none) round the body as painted, in place of Daylight UI's square ring. It hangs on
-- the ring's own frame, so it shows and pulses as Daylight UI has that.
local function threatGlow(s, c)
    local g = s.glow
    if not c then
        if g then ns.Passage.Frame(g.frame, false) end
        return
    end
    if not g then
        g = { frame = CreateFrame("Frame", nil, s.pieces.glow), spec = { lean = "bottom", side = "right", glow = {} } }
        g.frame:Hide()
        g.host = CreateFrame("Frame", nil, g.frame)
        g.host:SetAllPoints(s.bar)
        g.host:EnableMouse(false)
        g.housing = Render.Housing(g.host, { id = "plateThreat", under = BODY_UNDER })
        s.glow = g
    end
    g.host:SetFrameLevel(s.body:GetFrameLevel())
    local body, spec, look, line = s.bodySpec, g.spec, S.threatGlow, s.keyline
    spec.w, spec.h, spec.scale, spec.cut, spec.tail = body.w, body.h, body.scale, body.cut, body.tail
    spec.glow.color, spec.glow.alpha, spec.glow.sigma = c, look.alpha, look.sigma
    spec.glow.spread = look.spread + body.border.size / 2 + (line.alpha > 0 and line.size or 0)
    Render.HousingPaint(g.housing, spec)
    ns.Passage.Frame(g.frame, true)
end

-- Frame levels from the bar's, B (D10's layered rail, as on the Player and Target): the body's
-- edge at B + 1 over Daylight UI's fill and prediction, the body's well, face and hatch on the
-- bar at B; the rail and the level compartment RAIL_DEPTH under it, their strokes at B - 1, so
-- the body draws over the rail's foot and its top line stays whole; the white line, the body's bloom
-- and shadow under the rails (BODY_UNDER). The texts and crest stand over all of it.
local function levels(s)
    local L = s.pieces.hp:GetFrameLevel() or 0
    local B = s.bar:GetFrameLevel() or (L + 1)
    s.root:SetFrameLevel(L)
    s.body:SetFrameLevel(B)
    s.line:SetFrameLevel(math.max(0, B + BODY_UNDER))
    s.levelBox:SetFrameLevel(math.max(0, B - RAIL_DEPTH))
    s.rail:SetFrameLevel(math.max(0, B - RAIL_DEPTH))
    s.words:SetFrameLevel(L + 8)
    if s.shade then s.shade.shade.frame:SetFrameLevel(B + Render.MATERIAL_LEVELS.overlay) end
    for _, b in ipairs(s.bands) do b.band.frame:SetFrameLevel(b.bar:GetFrameLevel()) end
end

-- Daylight UI's guild line and faction crest go back to where it places them, once PenUltimate UI has
-- moved either. Its own placing runs PenUltimate UI's hooks, which leave the plate alone meanwhile.
-- Daylight UI's placing calls both, so it waits while the client refuses either.
local function giveBack(s)
    if not s.moved then return true end
    if refused(s.guild) or refused(s.pieces.faction) then return false end
    s.placing = true
    local ok = DP.Replace(s.p)
    s.placing = nil
    if ok then s.moved = nil end
    return ok
end

-- Daylight UI's guild line and its class copies at the alpha Daylight UI gave them.
local function letGuild(s)
    let(s, s.guild)
    local copies = s.pieces.subCopies
    if copies then for _, fs in pairs(copies) do let(s, fs) end end
end

-- The identity back to Daylight UI: no rail, compartment or crest, and the name, its class
-- copies, the level, the dragon, the guild line and the faction crest as Daylight UI had them.
-- why names the rule that stood the rail down (s.railWhy), for the Studio and the tests.
local function railAway(s, why)
    s.railWhy = why
    s.factionBy = nil
    giveBack(s)
    Render.HousingAway(s.levelHousing)
    Render.HousingAway(s.railHousing)
    s.levelBox:Hide()
    s.rail:Hide()
    if s.fitBar then s.fitBar:Hide() end
    s.nameText:Hide()
    s.levelText:Hide()
    s.skull:Hide()
    s.crest:Hide()
    Render.CellAway(s.crestBox)
    s.railAt = nil
    s.railBase, s.railTop, s.nameTop, s.railFoot, s.railFit, s.railOver = nil, nil, nil, nil, nil, nil
    let(s, s.name)
    local copies = s.pieces.copies
    if copies then for _, fs in pairs(copies) do let(s, fs) end end
    let(s, s.level)
    let(s, s.dragon)
    letGuild(s)
    if s.refused then undo(s) end
end

-- The regions of PenUltimate UI's directly under region r of skin s, from s's own records: the
-- root's frames and the housings' under frames, the text frame's texts and crest, and a
-- housing's own (Render.HousingKids). nil for a region with nothing of PenUltimate UI's under it.
local function kids(s, r)
    if r == s.root then
        local out = { s.body, s.line, s.levelBox, s.rail, s.words, s.ghostBar, s.shade and s.shade.shade.frame }
        for _, h in ipairs(s.housings) do
            if h.under then out[#out + 1] = h.under end
        end
        return out
    end
    if r == s.words then return { s.nameText, s.levelText, s.skull, s.crest } end
    if r == s.line then
        local out = {}
        for _, ink in pairs(s.round.inks) do for _, t in ipairs(ink.quads) do out[#out + 1] = t end end
        return out
    end
    for _, h in ipairs(s.housings) do
        local out = Render.HousingKids(h, r)
        if out then
            if r == s.rail then
                out[#out + 1] = s.crestBox.fill
                for _, t in ipairs(s.crestBox.ink.quads) do out[#out + 1] = t end
            end
            return out
        end
    end
    return nil
end

-- Hides what region r shows: r itself, or when the client refuses r, each region under it the
-- same way. True when nothing under r can show. Each region is asked IsForbidden before its
-- one call.
local function shut(s, r)
    if not refused(r) and Daylight.Run(r.Hide, r) == true then return true end
    local list = kids(s, r)
    if not list then return false end
    s.reopen = true
    local all = true
    for _, c in ipairs(list) do
        if not shut(s, c) then all = false end
    end
    return all
end

-- == The ghost's timers and fade ==
--
-- A wait and a fade each run on one cancelable game timer (C_Timer.NewTimer) with the skin's
-- one callback. Ending a wait or a fade cancels its timer, so a callback only ever runs for the
-- wait or fade that started it, whatever the plate shows since.
--
-- PenUltimate UI eases the ghost texture's alpha itself. One frame drives every fading ghost, and its
-- OnUpdate is set only while one eases. A fade ends by dropping its record (easing), so it ends
-- whether or not the client still answers the texture. Each step asks the skin and the texture
-- first; a refused one ends the fade with no call.

local easing = {}   -- skin -> true while its ghost eases
local easeDriver

-- Cancels the pending wait; the ghost no longer holds.
local function waitEnd(g)
    local t = g.wait
    g.wait, g.holding = nil, nil
    if t then t:Cancel() end
end

-- Ends a running fade: its timer canceled, its ease dropped, the ghost back at its set opacity.
-- quiet, or a ghost texture the client refuses, calls nothing; the next draw owes the opacity.
local function fadeEnd(s, quiet)
    local g = s.ghost
    local t = g.fade
    g.fade = nil
    if t then t:Cancel() end
    easing[s] = nil
    if not g.fading then return end
    g.fading = nil
    local tex = s.tex.ghost
    if quiet or refusedOwn(tex) then
        g.restore = true
        return
    end
    tex:SetAlpha(g.alpha or 1)
    g.restore = nil
end

-- The ghost's pending work ends with no call: a refused or ended lifecycle draws no more ghost.
local function ghostHalt(s)
    waitEnd(s.ghost)
    fadeEnd(s, true)
end

-- A ghost region refused, or a ghost call failed: nothing more of the ghost in this lifecycle,
-- and the skin refused, so the plate's own routes undo it once Daylight UI finds it usable.
local function ghostRefuse(s)
    ghostHalt(s)
    s.refused = true
end

-- The ghost ends for the lifecycle: nothing pending, the next one starts at the unit's health.
local function ghostRetire(s)
    waitEnd(s.ghost)
    fadeEnd(s)
    s.ghost.fresh = true
end

-- One step of skin s's ease, dt seconds on: Daylight UI's ease out (Motion.lua Motion.Tween,
-- 1 - (1 - p)^3) from the set opacity to 0. At its end the ghost holds 0 for the fade's timer.
local function easeStep(s, dt)
    local g = s.ghost
    if not s.on or s.refused or s.ended then return ghostHalt(s) end
    local tex = s.tex.ghost
    if refusedOwn(tex) then return ghostRefuse(s) end
    g.easeT = g.easeT + dt
    local p = g.easeT / g.easeDur
    if p >= 1 then
        easing[s] = nil
        tex:SetAlpha(0)
        return
    end
    tex:SetAlpha((g.alpha or 1) * (1 - p) ^ 3)
end

local function easeTick(self, dt)
    dt = type(dt) == "number" and dt or 0
    for s in pairs(easing) do
        if not Daylight.Run(easeStep, s, dt) then ghostRefuse(s) end
    end
    if next(easing) == nil then self:SetScript("OnUpdate", nil) end
end

-- Eases skin s's ghost to 0 over dur seconds; at once while Daylight UI's motion is off.
local function easeOut(s, dur)
    local tex = s.tex.ghost
    if not Daylight.MotionOn() or dur <= 0 then
        tex:SetAlpha(0)
        return
    end
    local g = s.ghost
    g.easeT, g.easeDur = 0, dur
    easing[s] = true
    easeDriver = easeDriver or CreateFrame("Frame")
    easeDriver:SetScript("OnUpdate", easeTick)
end

-- The class layers over skin s's face (Render.ClassLayers), empty until a hidden class made them.
local NO_LAYERS = {}
local function classLayers(s)
    local sets = s.tex.classes
    return sets and sets.face.layers or NO_LAYERS
end

-- Undoes skin s whole: every held Daylight UI alpha written back first, then the root hidden,
-- then the textures on Daylight UI's bar one by one. A root the client refuses stays shown, so
-- the regions under it are hidden instead (shut). A region the client refuses is skipped, never
-- called; it stays owed (dirty) and the skin refused, for a later route to finish.
undo = function(s)
    s.on = false
    ghostRetire(s)
    s.factionBy = nil
    local left = not giveBack(s)
    if not ns.PlateCast.Away(s) then left = true end
    for r in pairs(s.held) do
        if not let(s, r) then left = true end
    end
    for r in pairs(s.shown) do
        if not letShown(s, r) then left = true end
    end
    for r in pairs(s.leans) do
        if not upright(s, r) then left = true end
    end
    if not safely(s.root, "Hide") then
        left = true
        shut(s, s.root)
    end
    if s.glow and not safely(s.glow.frame, "Hide") then left = true end
    for _, b in ipairs(s.bands) do
        if not safely(b.band.frame, "Hide") then left = true end
    end
    for _, key in ipairs(TEX) do
        local t = s.tex[key]
        if t and not safely(t, "Hide") then left = true end
    end
    for _, t in pairs(classLayers(s)) do
        if not safely(t, "Hide") then left = true end
    end
    s.railBase, s.railTop, s.nameTop, s.railOver = nil, nil, nil, nil
    s.dirty = left
    if left then s.refused = true end
    fitStack(s)
    seenBy(s)
end

-- Skin s still has something on its plate: drawn, or an undo that skipped a refused region.
local function owes(s) return s.on == true or s.dirty == true end

-- No more drawing in this lifecycle; the skin undone now.
local function refuse(s)
    s.refused = true
    undo(s)
end

-- Puts plate s back as Daylight UI drew it.
local function release(s)
    if s and owes(s) then undo(s) end
end

-- The skin of plate frame in its current lifecycle, with the cleanup it owes done first. A skin
-- that owes cleanup and is refused, or belongs to an earlier lifecycle (FrameRemoved seen since,
-- or another unit), is undone when Daylight UI's own test finds the plate usable. A frame whose
-- old skin cannot be undone yet stays in the old lifecycle, refused. A new lifecycle starts
-- refused while anything is still owed.
begin = function(frame)
    local s = states[frame]
    if not s then return nil end
    local unit = DP.Unit(frame)
    local fresh = s.ended or unit ~= s.unit
    if (fresh or s.refused) and owes(s) then
        if DP.Usable(frame) ~= true then
            s.refused = true
            ghostHalt(s)
            return s
        end
        undo(s)
    end
    if fresh then s.ended, s.arrives, s.unit, s.refused, s.hidden = false, true, unit, s.dirty == true, nil end
    return s
end

-- Runs f(...) for Daylight UI plate frame in its current lifecycle while Daylight UI's own test
-- finds the plate usable. A plate refused in this lifecycle is not drawn; one the test refuses
-- now is marked refused. Nothing runs while the test cannot be read. An error is reported once,
-- refuses the lifecycle and undoes the skin.
guard = function(frame, f, ...)
    local s = begin(frame)
    if s and s.refused then return end
    local usable = DP.Usable(frame)
    if usable == nil then return end
    if not usable then
        if s then
            s.refused = true
            ghostHalt(s)
        end
        return
    end
    if Daylight.Run(f, ...) then return end
    s = states[frame]
    if not s then
        barred[frame] = DP.Unit(frame) or true
        return
    end
    s.refused = true
    ghostHalt(s)
    if owes(s) and DP.Usable(frame) == true then undo(s) end
end
Plates.Guard = guard

-- Every region a draw calls answers: PenUltimate UI's frames, texts and bar textures, every region
-- of its three housings (Render.HousingAny), and the Daylight UI pieces it reads or holds,
-- the guild line included.
local OWN = { "root", "body", "line", "levelBox", "rail", "words", "ghostBar", "nameText", "levelText", "skull", "crest", "bar", "name", "level",
    "dragon", "guild" }
local PIECES = { "hp", "holder", "shell", "outline", "faction" }

local function inkRefused(ink)
    for _, t in ipairs(ink.quads) do if refusedOwn(t) then return true end end
    return false
end

local function reachable(s)
    for _, key in ipairs(OWN) do if refused(s[key]) then return false end end
    for _, key in ipairs(TEX) do if refused(s.tex[key]) then return false end end
    for _, t in pairs(classLayers(s)) do if refused(t) then return false end end
    local tex = s.tex
    if refused(tex.past) or tex.print and refused(tex.print.frame) then return false end
    if tex.masks then for _, mk in ipairs(tex.masks) do if refused(mk) then return false end end end
    if tex.tails then for _, mk in ipairs(tex.tails) do if refused(mk) then return false end end end
    local pc = s.pieces
    for _, key in ipairs(PIECES) do if refused(pc[key]) then return false end end
    local copies, subCopies = pc.copies, pc.subCopies
    if copies then for _, fs in pairs(copies) do if refused(fs) then return false end end end
    if subCopies then for _, fs in pairs(subCopies) do if refused(fs) then return false end end end
    if s.ring then for _, t in pairs(s.ring) do if refused(t) then return false end end end
    if refused(s.light) then return false end
    local g = s.glow
    if g and (refused(pc.glow) or refusedOwn(g.frame) or Render.HousingAny(g.housing, refusedOwn)) then return false end
    local sh = s.shade
    if sh and (refused(sh.veil) or refused(sh.bar) or refusedOwn(sh.shade.frame)) then return false end
    for _, b in ipairs(s.bands) do
        if refused(b.fill) or refusedOwn(b.band.frame) then return false end
    end
    for _, h in ipairs(s.housings) do
        if Render.HousingAny(h, refusedOwn) then return false end
    end
    if refusedOwn(s.crestBox.fill) or inkRefused(s.crestBox.ink) then return false end
    for _, ink in pairs(s.round.inks) do if inkRefused(ink) then return false end end
    return true
end

-- == Drawing ==

-- Skin s's setting key, from the set it draws with.
local function get(s, key) return opt(key, s.set) end

-- Skin s's setting key in reference px, as whole px at the skin's scale.
local function px(s, key) return math.floor(get(s, key) * s.k + 0.5) end

local function color(s, key)
    local c = get(s, key)
    return type(c) == "table" and c or Plates.Defaults()[key]
end

-- Skin s's Threat look: "off", "fill" or "all".
local LOOKS = { off = true, fill = true, all = true }
Plates.LOOKS = LOOKS

local function lookOf(s)
    local v = get(s, "threatLook")
    return LOOKS[v] and v or "off"
end

-- One physical pixel in the bar holder's units, or nil. Every frame and text of a skin hangs
-- under the holder at its scale, so this one unit converts all their sizes.
local function unitOf(s)
    local ok, v = Daylight.Guarded(Geometry.Px, s.pieces.hp, 1)
    local u = ok and number(v) or nil
    if not u or u <= 0 then return nil end
    return u
end

-- Px per reference px: the plate's body height over the study's.
local function scaleOf(s)
    local _, h = Geometry.SizePx(s.pieces.hp)
    if type(h) ~= "number" or h <= 0 then return nil end
    return h / S.body
end

local function setFont(s, fs, key, px)
    local u = s.u
    if s.fontKey[fs] == key and s.fontPx[fs] == px and s.fontUnit[fs] == u then return end
    s.fontStyle.unit = u
    Render.Font(fs, key, px, s.fontStyle)
    s.fontKey[fs], s.fontPx[fs], s.fontUnit[fs] = key, px, u
end

-- The health bar's box inside the bar holder, in units: width, height, and how far its top
-- stands below the holder's (Daylight.Plates.BarBox, from Body.FitBar's own geometry).
local function barBox(s) return DP.BarBox(s.p) end

-- A text's height from its font size, or nil. Daylight UI reads the font of the name and the
-- guild line itself for their class copies (Style.CopyFace from Plate.lua:1701, 1706).
local function textHeight(fs)
    if not (fs and fs.GetFont) then return nil end
    local ok, _, size = Daylight.Guarded(fs.GetFont, fs)
    return ok and number(size) or nil
end

-- Where the rail may stand, in units above the bar's top: its base, the ceiling under the aura
-- rows, and the room the guild line takes over the rail while the set shows it (show). nil when
-- the name is not shown "above" the bar, or a value cannot be read.
--
-- Only "above" is proved clear. A name off a top corner reserves its space at that corner, and
-- Daylight UI's debuff row stays centered over the bar from the lift (Plate.PlaceSpots,
-- Plate.lua:2963-2967), so a rail across the bar would stand in the row.
--
-- At "above" Daylight UI places the name first, its bottom at lift + NAME_GAP + nameY over the
-- holder's top (Plate.lua:2866-2871, Spots.lua:98-121). The rows after it start past the
-- name's room, the name and a shown guild line with 1 between and 1 over, counted from
-- lift + NAME_GAP whatever the nudge (room and place, Plate.lua:2713-2719, 2910-2913). The
-- ceiling is that box's top less the 1 over it. The base is the bar's top or the top of the
-- combo row (Combo.lua:199-204).
--
-- Daylight UI puts a shown guild line under the name, next to the bar (placeName,
-- Plate.lua:2817-2819), and counts the aura rows past both. The rail stands on the bar as it
-- does without one. A guild line the set shows is moved to stand 1 over the rail (layoutRail),
-- so its room is 1 and its height; a held one takes none.
local function railRoom(s, T, lift, show)
    local name, guild = s.name, s.guild
    if not (name and name:IsShown()) then return nil end
    local gap, nh = DP.NameGap(), textHeight(name)
    if not (DP.NameSpot() == "above" and gap and nh) then return nil end
    local base, y = lift > 0 and T + lift or 0, T + lift + gap
    if not (guild and guild:IsShown()) then return base, y + nh, 0 end
    local gh = textHeight(guild)
    if not gh then return nil end
    return base, y + gh + 1 + nh, show and 1 + gh or 0
end

-- The game keeps stacked plates apart by the drawn plate, from the rail's top to under the cast bar. The rail's height
-- is the other plates' on the target too, so a change of target moves no plate. With no rail, Daylight UI's box stands.
-- placed: Daylight UI has just placed its own.
fitStack = function(s, placed)
    local over, strip = s.on and not s.refused and s.railOver or nil, nil
    s.stackRail, s.stackRun = s.railOver, stackRun
    if over then strip = (opt("railHeight", "other") + opt("railY", "other")) / S.body end
    DP.FitStack(s.p, strip, over and over + S.stackGap, placed)
end

-- Daylight UI's faction crest left of the rail, its middle on the rail's face, at its own size.
-- Daylight UI hangs it left of the name's text (Plate.PlaceFaction), so its place followed the
-- name's length and could fall on the rail.
local function placeFaction(s)
    local icon, by = s.pieces.faction, s.factionBy
    if not (icon and by) then return end
    icon:ClearAllPoints()
    icon:SetPoint("RIGHT", by, "LEFT", -s.factionGap, s.factionUp)
    s.moved = true
end

-- The level's color, by the set's choice: Daylight UI's own setting for it, how hard the unit is
-- for the player, or the set's color. A level the game hides is red unless the set has a color of its
-- own (Style.LevelTone). A secret level only asks by the unit.
local function levelInk(s)
    local how = get(s, "levelSource")
    if how == "custom" then return color(s, "levelColor") end
    local lv = number(ask(api(s, "UnitLevel"), s.unit))
    if how == "daylight" and not (lv and lv < 1) then
        local mode = DP.Setting("levelColor")
        if mode == "white" then return Style.Ink("VALUE") end
        if mode == "accent" then return Style.LevelTone(lv, Style.Accent()) end
        local own = mode == "custom" and DP.Setting("levelCustom")
        if type(own) == "table" then return own end
    end
    local c = (s.fix and s.fix.LevelColor or Daylight.LevelColor)(s.unit, lv)
    return Style.LevelTone(lv, c) or S.level.ink
end

-- How far a rail's stroke reaches from its housing's left, in px: housing g (w, h) drawn in
-- whole px, its top right corner bevelled cut px with its angle inset px in, its border size px
-- wide (Construct.BorderRing): the angle's stroke, centered, runs on to the bottom stroke's lower side; a square end's
-- fills its pixel.
local function railReach(g, cut, size)
    local w, h = math.floor(g.w + 0.5), math.floor(g.h + 0.5)
    if h <= 0 then return w end
    if cut <= 0 then
        local _, right = Construct.Settle(w, size)
        return right
    end
    local _, bottom = Construct.Settle(h, size)
    return w + (size / 2 * math.sqrt(cut * cut + h * h) + (bottom - h) * cut) / h
end

-- Text t as it reads on the rail. Daylight UI writes a color for each letter into a name in the class gradient, which
-- stands over the text's own; each moves toward black, or white on a dark rail, only as far as it must to read there.
-- A rail that is half clear or more has no ground of its own, so its names keep their colors.
local function legible(s, t)
    if secret(t) or type(t) ~= "string" or get(s, "railWellAlpha") <= 0.5 then return t end
    local well = color(s, "railWellColor")
    local n = s.legible
    if n.from == t and n[1] == well[1] and n[2] == well[2] and n[3] == well[3] then return n.to end
    n.from, n[1], n[2], n[3] = t, well[1], well[2], well[3]
    n.to = t:gsub("|c(%x%x)(%x%x)(%x%x)(%x%x)", function(a, r, g, b)
        local c = { tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255 }
        c = Style.InkOn({ well }, { c, 0 }, { c, 1 })
        return ("|c%s%02x%02x%02x"):format(a, math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
    end)
    return n.to
end

-- Geometry g with its housing run on foot px below its face, and its end's slant for that height.
-- The end leans in toward the foot, so the housing is as wide as its face. The table is g's own, written over at each call.
local function slab(g, cut, foot)
    local whole = g.whole
    if not whole then
        whole = {}
        g.whole = whole
    end
    whole.w, whole.h, whole.side = g.w, g.h + foot, g.side
    return whole, g.h > 0 and cut * (g.h + foot) / g.h or cut
end

-- The white line round drawn skin s (Render.RoundPaint).
local function outline(s)
    if not s.on or s.refused then return end
    local kl, b, k, r, at = s.keyline, s.bodySpec, s.k, s.railAt, s.bodyAt
    if kl.alpha <= 0 or kl.size <= 0 then return Render.RoundAway(s.round) end
    local function rim(alpha, size) return alpha > 0 and math.floor(size * k / 2 + 0.5) or 0 end
    at.w, at.h, at.cut, at.rim = b.w, b.h, b.cut * k, rim(b.border.alpha, b.border.size)
    if r then
        r.rim = rim(get(s, "railEdgeAlpha"), get(s, "railEdgeSize"))
        r.from = s.levelBox:IsShown() and s.levelBox or s.rail
    end
    Render.RoundPaint(s.round, at, r, s.u, kl.size * k, kl.color, kl.alpha)
end

-- The rail, the level compartment and the crest (040-R2 I), laid out from the plate's current
-- name, level, rank and size. The whole rail is decided before any Daylight UI text is held. The
-- rail's height, the name's, the level's and the crest's sizes are drawn as set (D14): a rail
-- taller than the room under the aura rows, or a text taller than the face, overlaps what it
-- meets. A name longer than its room is cut off (owner, 2026-12-17).
--
-- A name the client keeps secret (a dungeon fight) cannot be measured, so a fitted rail is laid
-- out elastic. It is drawn at its shortest with its bevel's strokes pinned to its frame's right
-- (Render.HousingPaint pin), and that right end hangs from an unseen bar's fill (s.fitBar)
-- whose value is the name's secret width, clamped between the rail's shortest and longest.
--
-- The rail is layered behind the body (D10, docs/tasks/rail-layered.yaml): each housing is whole
-- and, while it stands over the body's top line, runs on below its face by its foot
-- (Construct.RailFoot), so its bottom stroke lies under the body's top line, which draws over it.
-- Past the body's ends it stands flush. Its width is the name's fit, the body's, or a length;
-- it overhangs the body's ends by its own amounts and moves by its offsets. Rail X and Rail Y
-- move it and change nothing else; the width rules run at X 0.
local function placeRail(s)
    if not s.on then return end
    s.rank = rankOf(s)
    if not DP.Pieces(s.p, s.pieces) then return release(s) end
    if not (s.hooked and (s.fix or railHooks) and get(s, "rail") ~= false and DP.Claimed() == false) then return railAway(s, "off") end
    local lift = DP.ComboLift(s.p)
    local Wu, _, T = barBox(s)
    if not (lift and Wu) then return railAway(s, "box") end
    local showGuild = get(s, "showGuild") == true
    local base, top, over = railRoom(s, T, lift, showGuild)
    if not base then return railAway(s, "spot") end
    local k, bar, unit = s.k, s.bar, s.u
    local dx, dy = px(s, "railX"), px(s, "railY")
    local H = math.floor(get(s, "railHeight") * k + 1e-6)
    local W = Wu / unit
    local levelOn = s.level ~= nil and s.level:IsShown() == true
    local lw = levelOn and math.floor(get(s, "levelWidth") * k + 0.5) or 0
    local font = S.name.font
    local namePx, levelPx = get(s, "nameSize") * k, get(s, "levelSize") * k
    local rank = s.rank
    local cs = (rank and get(s, "crest") ~= false) and math.floor(get(s, "crestSize") * k + 0.5) or 0
    local edgeA, edgeSize = get(s, "railEdgeAlpha"), get(s, "railEdgeSize")

    -- The crest's box at the rail's end: the crest with room on both sides, its line, half the rail's own, and half the slant.

    local line = edgeA > 0 and edgeSize * k or 0
    local box = cs > 0 and math.floor(cs + (2 * S.crest.pad + get(s, "railCut") / 2) * k + 1.5 * line + 0.5) or 0

    -- The rail's span in px from the body's left: from its left overhang to the name's fit, the
    -- body's right end or its length, with the right overhang past the first two. It starts where
    -- it ends flat on the body's top line (Construct.RailStart).

    local mode = get(s, "railWidth")
    local cut, pad = get(s, "railCut") * k, S.rail.pad * k
    local body = s.bodySpec
    local start = Construct.RailStart(body.cut * k, body.h, body.border.alpha > 0 and body.border.size * k or 0, lw > 0 and cut or 0, H, line)
    local left = start - px(s, "railOverhangLeft")
    local avail = W - S.rail.room * k - left
    local text = s.name:GetText()
    local ohR, gap = px(s, "railOverhangRight"), S.rail.gap * k
    local right, shortest
    if mode == "full" then
        right = W + ohR
    elseif mode == "length" then
        right = left + math.max(lw + box, px(s, "railLength"))
    else
        local tw, least = measured(s.nameWidth, font, namePx, text), S.rail.min * k
        if tw then
            tw = math.max(least, tw + gap) + box
        else
            tw = avail
            if secret(text) and lw + least + box < avail then shortest = math.floor(lw + least + box + 0.5) - lw + ohR end
        end
        right = left + math.floor(math.min(avail, lw + tw) + 0.5) + ohR
    end
    local nw = right - left - lw

    -- The foot lies behind the body, so a rail has one only while it stands wholly over the body's
    -- top line: the compartment's left to the housing's right.
    -- A rail past either end is flush instead: its bottom stroke lies on the body's top line,
    -- whole where it overhangs, and its slant meets the body's top line.

    local geo, railCut = s.railGeo, get(s, "railCut")
    geo.w, geo.h = nw, H
    local foot = Construct.RailFoot(edgeSize, k)
    local g, rcut = slab(geo, railCut, foot)
    local x0 = left + dx
    if x0 < start - 1e-6 or x0 + lw + g.w > W + 1e-6 then
        foot = 0
        g, rcut = slab(geo, railCut, foot)
    end

    -- A rail ending over the body keeps its outline inside the body's. The miter at its slant's
    -- top reaches past the housing's end (railReach), so the rail gives up the whole px that
    -- would show past the body's last stroke column. A rail past the body's right keeps its
    -- whole outline.

    if x0 + lw + g.w <= W + 1e-6 then
        local bodyEdge = get(s, "edgeAlpha") > 0 and get(s, "edgeSize") * k or 0
        local _, bodyEnd = Construct.Settle(math.floor(W + 0.5), bodyEdge)
        bodyEnd = math.ceil(bodyEnd - 1e-9)
        local over = math.ceil(x0 + lw + railReach(g, rcut * k, line) - bodyEnd - 1e-9)
        if over > 0 then
            nw = nw - over
            geo.w = nw
            g, rcut = slab(geo, railCut, foot)
        end
    end

    -- The name ends short of the crest's box, or at the rail's slant, and before the body's right.

    local nameEnd = math.max(1, math.min(nw - (box > 0 and box + pad or cut), W - left - lw) - pad)

    local lv
    if levelOn then lv = s.level:GetText() end

    -- The elastic fit: the rail's shortest housing, its strokes past the bevel's foot pinned to
    -- the frame's right. The longest is g, trimmed as above.

    local lo, pin
    if shortest and shortest < nw then
        local short = s.railGeoShort or {}
        s.railGeoShort = short
        short.w, short.h, short.side = shortest, H, "right"
        lo = slab(short, railCut, foot)
        pin = math.floor(lo.w - rcut * k - line - 2)
        if pin <= 0 then lo, pin = nil, nil end
    end
    s.railWhy = nil
    s.railBase, s.railTop, s.nameTop, s.railOver = base + dy * unit, base + (dy + H) * unit, top, over
    local edge = s.edge
    s.railFoot = foot
    local y0 = base + (dy - foot) * unit
    local up = foot / 2 * unit

    -- The level compartment.

    if lw > 0 then
        local f = s.levelBox
        f:ClearAllPoints()
        f:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", (left + dx) * unit, y0)
        f:SetSize(lw * unit, (H + foot) * unit)
        f:Show()
        local spec = s.levelSpec
        spec.w, spec.h, spec.scale, spec.cut = lw, H + foot, k, rcut
        local boxed = get(s, "levelOn") ~= "text"
        spec.well.color, spec.well.alpha = boxed and levelInk(s) or color(s, "levelWellColor"), get(s, "levelWellAlpha")
        spec.border.color, spec.border.alpha, spec.border.size = edge, edgeA, edgeSize
        Render.HousingPaint(s.levelHousing, spec)
        local t = s.levelText
        setFont(s, t, font, levelPx)
        t:SetText(lv)
        t:ClearAllPoints()

        -- Centered between the compartment's slant and its right side at its own width, so a level
        -- wider than the compartment runs past its sides.

        t:SetPoint("CENTER", f, "CENTER", cut / 4 * unit, up)
        t:SetWidth(0)
        t:SetJustifyH("CENTER")
        local alpha = get(s, "levelAlpha")
        Render.TextColor(t, boxed and color(s, "levelInk") or levelInk(s), alpha)

        -- A level the game hides is the skull, as on the target frame, on whole px from the box's corner.

        local level = number(ask(api(s, "UnitLevel"), s.unit))
        local skull = level ~= nil and level <= 0 and alpha > 0 and levelPx > 0
        if skull then
            local n = ns.Media.SkullSize(levelPx, H)
            s.skull:ClearAllPoints()
            s.skull:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", math.floor(lw / 2 + cut / 4 - n / 2 + 0.5) * unit,
                (foot + math.floor((H - n) / 2 + 0.5)) * unit)
            s.skull:SetSize(n * unit, n * unit)
            Render.TintedIconPaint(s.skull, "skull", n, boxed and Style.COMIC.paper or levelInk(s), alpha)
        end
        s.skull:SetShown(skull)
        t:SetShown(alpha > 0 and not skull)
    else
        Render.HousingAway(s.levelHousing)
        s.levelBox:Hide()
        s.levelText:Hide()
        s.skull:Hide()
    end

    -- The name rail, from the compartment's right edge, its right top corner beveled; the bevel
    -- runs on along its own line over the foot (Construct.RailWithFoot).

    local f = s.rail
    local x = (left + lw + dx) * unit
    f:ClearAllPoints()
    f:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", x, y0)
    local spec = s.railSpec
    if lo then

        -- The housing is the name's width plus rest: the gap after it, the crest's box, the right
        -- overhang and the foot's growth. The bar spans the housing's shortest to its longest, and its range is
        -- the name's width over that span, in the measurer's units, so the fill ends where the
        -- housing should.

        local v, mu = Render.SecretWidth(font, namePx, "", text)
        local rest = g.w - nw + ohR + gap + box
        local fb = s.fitBar
        if not fb then

            -- The fit's helper, made on the first secret name: an unseen bar whose fill ends
            -- where the rail should.

            fb = Render.CarrierBar(s.root)
            fb:SetAlpha(0)
            s.fitBar = fb
        end
        fb:ClearAllPoints()
        fb:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", x + lo.w * unit, y0)
        fb:SetSize((g.w - lo.w) * unit, g.h * unit)
        fb:SetMinMaxValues((lo.w - rest) * mu, (g.w - rest) * mu)
        fb:SetValue(v)
        fb:Show()
        f:SetPoint("TOPRIGHT", fb:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
        spec.w, spec.h, spec.pin = lo.w, lo.h, pin
        local fit = s.fitSpan or {}
        fit.lo, fit.hi, fit.rest, fit.unit = lo.w, g.w, rest, mu
        s.fitSpan, s.railFit = fit, fit
    else
        f:SetSize(g.w * unit, g.h * unit)
        if s.fitBar then s.fitBar:Hide() end
        spec.w, spec.h, spec.pin = g.w, g.h, nil
        s.railFit = nil
    end
    f:Show()
    spec.scale, spec.cut = k, rcut
    spec.well.color, spec.well.alpha = color(s, "railWellColor"), get(s, "railWellAlpha")
    spec.border.color, spec.border.alpha, spec.border.size = edge, edgeA, edgeSize
    Render.HousingPaint(s.railHousing, spec)
    local at = s.railBox
    at.x, at.w, at.h, at.foot = x0, lw + (lo or g).w, g.h, foot - dy - base / unit
    at.lead, at.cut, at.elastic = lw > 0 and rcut * k or 0, rcut * k, lo ~= nil
    s.railAt = at
    local t = s.nameText
    setFont(s, t, font, namePx)
    t:SetText(legible(s, text))
    t:ClearAllPoints()
    t:SetPoint("LEFT", f, "LEFT", pad * unit, up)
    if lo then
        t:SetPoint("RIGHT", f, "RIGHT", -(g.w - pad - nameEnd) * unit, up)
    else
        t:SetWidth(nameEnd * unit)
    end
    t:SetJustifyH("LEFT")
    Render.TextColor(t, color(s, "nameColor"), get(s, "nameAlpha"))
    t:SetShown(get(s, "nameAlpha") > 0)

    -- The crest in its box at the rail's end, centered on the rail's face between the box's line and the slant.

    if cs > 0 then
        local c, o = s.crest, s.crestBox
        o.box:ClearAllPoints()
        o.box:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT")
        o.box:SetSize(box * unit, g.h * unit)
        local alpha = get(s, "crestAlpha")
        local boxed = get(s, "crestWellAlpha") * alpha
        local look, ink = s.crestLook, s.crestInk
        look.color, look.alpha = color(s, "crestWellColor"), boxed
        ink.color, ink.alpha, ink.size = edge, edgeA * boxed, line
        Render.CellPaint(o, box, g.h, rcut * k, "last", look, ink)
        c:ClearAllPoints()
        c:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -math.floor((box - 1.5 * line - cs) / 2 + line / 2 + cut / 4 + 0.5) * unit,
            (foot + math.floor((H - cs) / 2 + 0.5)) * unit)
        c:SetSize(cs * unit, cs * unit)
        Render.TintedIconPaint(c, rank, cs, Style.RANKS[rank].ink, alpha, nil, boxed > 0)
        c:SetShown(alpha > 0)
    else
        s.crest:Hide()
        Render.CellAway(s.crestBox)
    end

    -- Daylight UI's guild line, while the set shows it: whole, its left on the rail's left edge,
    -- 1 over the rail's face, free to run past the rail's right end. Above the bar Daylight UI
    -- gives it width 0, so it is as wide as its text and never cut short (placeName,
    -- Plate.lua:2801, 2811). Its class copies hang on its box (Plate.lua:1655) and move with it.

    if over > 0 then
        local g = s.guild
        g:ClearAllPoints()
        g:SetJustifyH("LEFT")
        g:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", x0 * unit, s.railTop + 1)
        s.moved = true
    end

    -- Daylight UI's faction crest left of the rail.

    s.factionBy = (s.fix or hooked.PlaceFaction) and (lw > 0 and s.levelBox or f) or nil
    s.factionGap, s.factionUp = math.floor(S.faction.gap * k + 0.5) * unit, up
    if s.pieces.factionOn then placeFaction(s) end

    -- Decided: the rail stands in for Daylight UI's name, its class copies (made at any time,
    -- Plate.lua:1630-1660), the level and, under a crest, the dragon. A shown guild line and its
    -- copies are held too unless the set shows them (Study 040-R2 draws none; owner,
    -- 2026-12-17); Daylight UI shows the line only through a placing, which lays the rail out
    -- again. The faction crest stays Daylight UI's, moved clear of the rail.

    hold(s, s.name)
    local copies = s.pieces.copies
    if copies then for _, fs in pairs(copies) do hold(s, fs) end end
    if lw > 0 then hold(s, s.level) else let(s, s.level) end
    if s.crest:IsShown() then hold(s, s.dragon) else let(s, s.dragon) end
    if showGuild then
        letGuild(s)
    elseif s.guild and s.guild:IsShown() then
        hold(s, s.guild)
        local subs = s.pieces.subCopies
        if subs then for _, fs in pairs(subs) do hold(s, fs) end end
    end
    if s.refused then undo(s) end
end

layoutRail = function(s)
    placeRail(s)
    if s.stackRail ~= s.railOver or s.stackRun ~= stackRun then fitStack(s) end
    outline(s)
end

-- == The ghost (D11: plates show the ghost health drain, Daylight UI's way, as on the Player) ==
--
-- Daylight UI's nameplates draw no ghost (DaylightUI_Nameplates at v3.0 has none; its ghost is
-- the unit frames', UnitFrames.lua UF.GhostRange), so PenUltimate UI draws its own on a skinned plate,
-- as the Player's V2 ghost does: a hidden helper bar (s.ghostBar) keeps the health from before a
-- drop, and the ghost texture on Daylight UI's bar, over PenUltimate UI's well, spans from the fill's
-- moving end to the helper's: only the part just lost, by anchors alone, so nothing of it lies
-- under the face at steady health. Only Daylight UI's own health update starts a wait
-- (Plate.UpdateHealth, hooked); the wait is one game timer and the drain is the client's glide,
-- so nothing runs at rest. Health goes straight into the helper's SetValue: a secret value is
-- never compared or measured.

local function ghostValue(s, v, glide)
    if glide then s.ghostBar:SetValue(v, glide) else s.ghostBar:SetValue(v) end
end

-- Whether the client still answers the ghost's two regions, both PenUltimate UI's: the helper bar and
-- the ghost texture. The health path and the timers ask these two only.
local function ghostReachable(s)
    return not refusedOwn(s.ghostBar) and not refusedOwn(s.tex.ghost)
end

-- The helper at v now, no ghost.
local function ghostFollow(s, v)
    local g = s.ghost
    g.to, g.fresh = v, nil
    waitEnd(g)
    fadeEnd(s)
    ghostValue(s, v)
end

-- A game timer of d seconds running f, or nil when the client has none.
local function timer(d, f)
    local T = rawget(_G, "C_Timer")
    local new = type(T) == "table" and T.NewTimer
    if type(new) ~= "function" then return nil end
    return new(d, f)
end

local function ghostDrain(s)
    local g = s.ghost
    if g.style == "fade" then
        local fade = Style.GHOST.fade
        g.fading = true
        g.fade = timer(fade, g.faded)
        easeOut(s, fade)
        if not g.fade then g.faded() end
        return
    end
    local E = rawget(_G, "Enum")
    local glide = E and E.StatusBarInterpolation and E.StatusBarInterpolation.ExponentialEaseOut
    ghostValue(s, g.to, glide and Daylight.MotionOn() and glide or nil)
end

local function waited(s)
    s.ghost.wait, s.ghost.holding = nil, nil
    if not s.on or s.refused or s.ended then return end
    if not ghostReachable(s) then return ghostRefuse(s) end
    ghostDrain(s)
end

local function faded(s)
    local g = s.ghost
    g.fade = nil
    if not g.fading then return end
    if not s.on or s.refused or s.ended then return ghostHalt(s) end
    if not ghostReachable(s) then return ghostRefuse(s) end
    ghostValue(s, g.to)
    fadeEnd(s)
end

-- The ghost's two timer callbacks, made once per skin, so a health tick builds no closure. Each
-- runs guarded: an error ends the ghost for the lifecycle.
local function ghostTimers(s)
    local g = s.ghost
    g.waited = function()
        if not Daylight.Run(waited, s) then ghostRefuse(s) end
    end
    g.faded = function()
        if not Daylight.Run(faded, s) then ghostRefuse(s) end
    end
end

local function ghostHold(s)
    local g = s.ghost
    g.holding = true
    g.wait = timer(g.delay, g.waited)
    if not g.wait then g.waited() end
end

-- Skin s's unit's health and its maximum, as the game gives them (maybe secret), or nil.
local function health(s)
    local okMax, max = Daylight.Guarded(api(s, "UnitHealthMax"), s.unit)
    local ok, v = Daylight.Guarded(api(s, "UnitHealth"), s.unit)
    if not (okMax and ok) or type(max) == "nil" or type(v) == "nil" then return nil end
    return v, max
end

local function healthNow(s, instant)
    local v, max = health(s)
    if type(v) == "nil" then return end
    s.ghostBar:SetMinMaxValues(0, max)
    local g = s.ghost
    if instant or g.fresh or not Daylight.MotionOn() then return ghostFollow(s, v) end
    local was = g.to
    if not secret(v) and not secret(was) and type(was) == "number" and v >= was then
        g.to = v
        if not (g.holding or g.fading) then ghostValue(s, v) end
        return
    end
    g.to = v
    if not (g.holding or g.fading) then ghostHold(s) end
end

-- Daylight UI set the plate's health (instant: a plate set up fresh, whose fill snaps). A drop
-- holds the ghost; a plain rise only follows, as the Player's does. The ghost's switch, wait and
-- style are the skin's from its last draw (s.ghost), so a tick reads no setting.
local function onHealth(p, instant)
    local s = states[p]
    if not (s and s.on and live) or s.refused or not s.ghost.on or not Plates.On() then return end
    if not ghostReachable(s) then return ghostRefuse(s) end
    if not s.ghost.waited then ghostTimers(s) end
    if not Daylight.Run(healthNow, s, instant) then ghostRefuse(s) end
end
Plates.OnHealth = onHealth

-- Daylight UI's color setting for each kind of mob it colors (Daylight.Plates.Kind).
local KIND_COLOR = { player = "enemyPlayerColor", boss = "bossColor", rare = "rareColor", quest = "questColor", caster = "casterColor" }

-- The printed layers over skin s's face from its set (Render.PlatePaint's comic).
local function printed(s)
    local c = s.comic
    c.tone.color, c.tone.alpha = Style.Tone(s.token, get(s, "toneAlpha"))
    if get(s, "toneSource") == "custom" then c.tone.color, c.tone.alpha = color(s, "toneCustom"), get(s, "toneAlpha") end
    c.tone.pitch = get(s, "tonePitch")
    c.shine.color, c.shine.alpha, c.shine.size, c.shine.y = color(s, "shineColor"), get(s, "shineAlpha"),
        get(s, "shineSize"), get(s, "shineY")
    c.slant.color, c.slant.alpha, c.slant.size = color(s, "slantColor"), get(s, "slantAlpha"), get(s, "slantSize")
    c.fade.alpha, c.fade.width = get(s, "fadeAlpha"), get(s, "fadeWidth")
    return c
end

-- Draws skin s for its lifecycle's unit from the plate's current size: the body, the face and
-- its track, the ghost, the rail. The set is the target's while Daylight UI marks the plate the
-- player's target, else the other plates'.
local function draw(s)
    if not DP.Pieces(s.p, s.pieces) then return release(s) end
    if not reachable(s) then return refuse(s) end
    local k, u = scaleOf(s), unitOf(s)
    local Wu, Hu = barBox(s)
    if not (k and u and Wu) then return release(s) end
    Plates.Stats.draws = Plates.Stats.draws + 1
    local unit = s.unit
    local target = DP.IsTarget(s.p)
    s.on, s.k, s.u, s.target, s.set = true, k, u, target, target and "target" or "other"
    levels(s)
    if s.arrives then
        s.arrives = false
        s.root:Hide()
        if s.shade then ns.Passage.End(s.shade.shade.frame) end
        ns.Passage.End(s.line)
        s.line:Hide()
    end
    ns.Passage.Frame(s.root, true)

    -- An undo that hid regions under a refused root (shut): the ones no draw sets each time
    -- shown again, the housings painted whole.

    if s.reopen then
        s.words:Show()
        s.ghostBar:Show()
        for _, h in ipairs(s.housings) do Render.HousingReopen(h) end
        s.reopen = false
    end
    -- The border's corner caps hang under its holder (Body.lua:111), so holding the holder at 0
    -- hides them; they are never held on their own.

    local pc = s.pieces
    hold(s, pc.holder)
    hold(s, pc.shell)
    if get(s, "targetOutline") == true or not s.outlineHooked then let(s, pc.outline) else hold(s, pc.outline) end
    if s.refused then return undo(s) end

    -- The set's Threat look (owner, 2026-12-17: in a group the plates look as solo): "off" shows
    -- no threat at all, "fill" Daylight UI's threat color on the face only, "all" the face and
    -- Daylight UI's own threat border, glow and pulse, in the plate's shape. Below "all" the pulse
    -- light is held; Daylight UI's border and glow ring are held on every skinned plate.

    local look = lookOf(s)
    local threat = look ~= "off" and DP.Threat(s.p) or nil
    if not s.threatHooked and DP.Setting("threat") == true then threatHooks(s) end
    if s.ring and s.ringHooked then for _, t in pairs(s.ring) do hold(s, t) end end
    if look == "all" then letShown(s, s.light) elseif s.lightHooked then holdShown(s, s.light) end
    if s.refused then return undo(s) end

    local pair = pairOf(s)
    s.unitPair = pair
    local tapped = DP.Tapped(s.p)
    if tapped then pair = S.tapped end

    -- An enemy player, boss, rare or caster in the color Daylight UI gives its kind, while that is on there. A quest
    -- mob goes by the set's choice: Daylight UI's tint where Daylight UI tints it (its questBar and questColor), the
    -- unit's pair, or the set's own color on every mob Daylight UI reads as a quest mob (p.questUnit, read while its
    -- quest marker or quest bar color is on). As in Daylight UI, a boss or rare keeps its own color and a caster yields
    -- to a quest color. Each beats the set's custom face colors. Daylight UI's settings are only read.

    s.questAlpha, s.quest = nil, DP.QuestUnit(s.p)
    local tint
    if not tapped then
        local how, kind = get(s, "questSource"), DP.Kind(s.p)
        if how == "custom" and s.quest and (kind == nil or kind == "quest" or kind == "caster") then
            tint, s.questAlpha = color(s, "questColor"), get(s, "questAlpha")
        elseif KIND_COLOR[kind] and (kind ~= "quest" or how == "daylight") then
            local q = DP.Setting(KIND_COLOR[kind])
            if type(q) == "table" and type(q[1]) == "number" then tint = q end
        end
    end
    if tint then
        s.questPair[1], s.questPair[2] = tint, Style.Mix(tint, S.questDark, S.questMix)
        pair = s.questPair
    end
    local edge = pair[1]
    if get(s, "edgeSource") == "custom" then edge = color(s, "edgeCustom") end
    if threat and look == "all" and DP.Setting("threatBorder") == true then edge = threat end
    s.pair, s.edge = pair, edge

    -- The body: edge, bloom and shadow round Daylight UI's bar. The bloom takes the edge's color
    -- or its own.

    s.body:Show()
    local body = s.bodySpec
    local bloom = get(s, "bloomSource") == "custom" and color(s, "bloomColor") or edge
    body.w, body.h, body.scale = Wu / u, Hu / u, k
    body.cut = get(s, "bodyCut")
    body.tail.cut = body.cut
    body.border.color, body.border.alpha, body.border.size = edge, get(s, "edgeAlpha"), get(s, "edgeSize")

    -- A white line on its way out keeps the look it had until it is gone.

    local kl = s.keyline
    local lined = get(s, "keylineAlpha") > 0 and get(s, "keylineSize") > 0
    if lined then kl.color, kl.alpha, kl.size = color(s, "keylineColor"), get(s, "keylineAlpha"), get(s, "keylineSize") end
    ns.Passage.Frame(s.line, lined)
    if not s.line:IsShown() then kl.alpha = 0 end
    body.glow.color, body.glow.alpha, body.glow.sigma = bloom, get(s, "bloomAlpha"), get(s, "bloomSize")
    body.glow.spread = get(s, "bloomSpread")
    body.shadow.color, body.shadow.alpha, body.shadow.sigma = color(s, "shadowColor"), get(s, "shadowAlpha"),
        get(s, "shadowSize")
    Render.HousingPaint(s.housing, body)
    threatGlow(s, look == "all" and s.ringHooked and s.pieces.glow and DP.Setting("threatGlow") == true and threat or nil)

    -- The face: the pair or the set's own two colors, or the threat color to the dark end; D
    -- keeps it to the bottom track unless Daylight UI marks the plate the player's target. A
    -- secret tapped answer adds the tapped face, with the threat color at its light end too.

    local lo, hi, a = pair[1], pair[2], s.questAlpha or get(s, "faceAlpha")
    local source = get(s, "faceSource")
    if not (tapped or tint) and source == "custom" then lo, hi = color(s, "faceLight"), color(s, "faceDark") end
    local hot = threat ~= nil
    if hot then lo, a = threat, get(s, "threatAlpha") end
    local top = 0
    if get(s, "body") ~= "C" and not target then
        local track = math.max(0, math.min(1, get(s, "track")))
        if track < 1 then top = Hu * (1 - track) end
    end
    local spec = s.paintSpec
    local face = spec.face
    face.lo, face.hi, face.alpha, face.tapFlag, face.solid = lo, hi, a, nil, source == "solid"
    face.file = Media.BarFile(get(s, "faceTexture"))
    local deny = api(s, "UnitIsTapDenied")
    if not tapped and type(deny) == "function" then
        local ok, flag = Daylight.Guarded(deny, unit)
        if ok and secret(flag) then
            face.tapFlag, face.tapLo, face.tapHi = flag, hot and threat or S.tapped[1], S.tapped[2]
        end
    end
    spec.top, spec.w, spec.h, spec.scale, spec.cut = top, body.w, body.h, k, body.cut
    spec.reverse = DP.Setting("reverseFill") == true
    spec.comic = printed(s)
    spec.well.color, spec.well.alpha = color(s, "wellColor"), get(s, "wellAlpha")

    -- Daylight UI's layers under the body held at 0, so each part of the body is one PenUltimate UI
    -- layer on its well. The game fades a whole plate with the camera (its occluded and distance
    -- alphas); a Daylight UI fill left under the face and the band above it would show through
    -- them as the plate fades. The fill and its class layers are held together or not at all,
    -- and not while Daylight UI's three-color pieces lie over the fill (Daylight.Plates.Stops):
    -- PenUltimate UI cannot hold those, so the veil covers them all above the track.

    local faceOn = a > 0 and s.fillHooked and s.classesHooked and not DP.Stops(s.fill)
    if faceOn then hold(s, s.fill) else let(s, s.fill) end
    if s.classes then
        for _, t in pairs(s.classes) do
            if faceOn then hold(s, t) else let(s, t) end
        end
    end

    -- A fill of Daylight UI's in sight leans with the body, and so does its threat light.

    local light = look == "all" and s.light or nil
    if light then lean(s, light, spec.reverse) end
    if faceOn then
        for r in pairs(s.leans) do
            if r ~= light and not upright(s, r) then s.refused = true end
        end
    else
        if lean(s, s.fill, spec.reverse) and DP.Stops(s.fill) then DP.LayStops(s.tex.bar) end
        for _, t in pairs(s.classes or {}) do lean(s, t, spec.reverse) end
    end
    if spec.well.alpha > 0 and s.backHooked then hold(s, s.back) else let(s, s.back) end
    if s.refused then return undo(s) end
    spec.veil = not faceOn
    if get(s, "hatch") ~= false then
        spec.hatch = s.hatchSpec
        spec.hatch.color, spec.hatch.alpha = color(s, "hatchColor"), get(s, "hatchAlpha")
    else
        spec.hatch = nil
    end

    -- The ghost follows the track's top and lies on the helper's fill. A new lifecycle's helper
    -- starts at the unit's health. The health path reads the set's ghost from s.ghost.

    local gs = s.ghostSpec
    gs.fill, gs.color, gs.alpha = s.ghostBar:GetStatusBarTexture(), color(s, "ghostColor"), get(s, "ghostAlpha")
    gs.on = get(s, "ghost") ~= false
    spec.ghost = gs
    local g = s.ghost
    local d = get(s, "ghostDelay")
    g.on, g.alpha, g.style = gs.on, gs.alpha, get(s, "ghostStyle")
    g.delay = type(d) == "number" and d >= 0 and d or Style.GHOST.delay
    if not gs.on then
        ghostRetire(s)
    elseif g.fresh then
        local v, max = health(s)
        if type(v) ~= "nil" then
            s.ghostBar:SetMinMaxValues(0, max)
            ghostFollow(s, v)
        end
    end
    gs.reverse = spec.reverse
    s.ghostBar:SetReverseFill(gs.reverse)
    Render.PlatePaint(s.tex, spec)
    if g.restore and not g.fading then
        s.tex.ghost:SetAlpha(gs.alpha)
        g.restore = nil
    end
    drawShade(s, body.h, spec.reverse)
    drawBands(s, spec.reverse)
    if s.refused then return undo(s) end
    layoutRail(s)
    ns.PlateCast.Draw(s)
    if s.refused then return undo(s) end
    seenBy(s)
end

-- == A preview's plate ==

-- A skin on plate p, one of the Settings Preview's own (Daylight.Plates.NewSample), its unit read
-- from fix, functions named as the game's. It is no live plate: no hook, paint or repaint above
-- reaches it. Nil when a piece is missing.
function Plates.NewSample(p, parts, fix) return build(p, parts, "sample", fix) end

-- Draws sample s as a live plate is drawn. was: the health it had before a hit, whose ghost holds.
function Plates.DrawSample(s, was)
    if s.on then ghostRetire(s) end
    draw(s)
    if not (s.on and s.ghost.on and was and Daylight.MotionOn()) then return end
    s.ghostBar:SetValue(was)
end

-- == Deciding a plate ==

-- Skin s may stay drawn: both switches and the hooks, no other painter claims the health fill
-- or background, its plate still shows its lifecycle's unit, the unit passes and the bar holder
-- shows (not name-only, not a badge minion, not the sample).
local function eligible(s)
    if not (running() and skinHooks) or s.refused or DP.HealthClaimed() ~= false then return false end
    if DP.Unit(s.p) ~= s.unit or not hostile(s.unit) then return false end
    local pc = s.pieces
    return not pc.sample and pc.hp:IsShown() == true
end

-- Daylight UI moved or changed the name, level or rank: the rail again on an eligible plate, and
-- the skin released on one that no longer is. A new scale is left to the layout that set it:
-- the plate's size and scale change only in Plate.Layout, whose hook draws whole after it.
relayout = function(s)
    if not s.on or s.refused then return end
    if not eligible(s) then return release(s) end
    if scaleOf(s) ~= s.k or unitOf(s) ~= s.u then return end
    if not reachable(s) then return refuse(s) end
    layoutRail(s)
end

-- Decides plate frame now: drawn whole when eligible, released when not.
local function settle(frame)
    local s = states[frame]
    if s and s.refused then return end
    local parts, unit = seen[frame], DP.Unit(frame)
    if not (running() and skinHooks and type(parts) == "table") then return release(s) end

    -- Another painter's health fill or background: PenUltimate UI steps back on every plate.

    if DP.HealthClaimed() ~= false or not hostile(unit) then return release(s) end

    -- A lifecycle that refused making the skin stays native until its unit leaves.

    if not s and barred[frame] ~= nil then
        if not secret(unit) and barred[frame] == unit then return end
        barred[frame] = nil
    end
    s = s or stateOf(frame, parts, unit)
    if not s then return end
    if not DP.Pieces(frame, s.pieces) or s.pieces.sample or not s.pieces.hp:IsShown() then return release(s) end
    draw(s)
end

-- == Daylight UI's paint, rechecks and layouts ==

-- Daylight UI checked the plate's eligibility again, or laid it out: settled again. A plate
-- PenUltimate UI never painted is skipped, and so is one that owes nothing while the plates are off.
local function onCheck(p)
    local s = states[p]
    if s == nil then
        if running() and seen[p] then guard(p, settle, p) end
        return
    end
    if running() or owes(s) then guard(p, settle, p) end
end

-- Daylight UI set the plate's target flag: a drawn plate whose flag changed is drawn again (its
-- size comes through Layout).
local function onTarget(p)
    local s = states[p]
    if not s then return end
    if s.dirty or (s.on and (s.refused or s.target ~= DP.IsTarget(p))) then guard(p, settle, p) end
end

-- Daylight UI repainted the rank mark: the rail again when the rank changed.
local function onRank(p)
    local s = states[p]
    if not s then return end
    if s.dirty or (s.on and s.refused) then return guard(p, settle, p) end
    if not (s.on and running()) or s.rank == rankOf(s) then return end
    guard(p, relayout, s)
end

-- Daylight UI placed the name and guild line again.
local function onSpots(p)
    local s = states[p]
    if not s or s.placing then return end
    if s.dirty or (s.on and s.refused) then return guard(p, settle, p) end
    if s.on then guard(p, relayout, s) end
end

-- Daylight UI read the mob's quest state again: a drawn plate whose quest mark changed is drawn
-- again, so the set's quest color follows it.
local function onQuest(p)
    local s = states[p]
    if not s then return end
    if s.dirty or (s.on and s.refused) then return guard(p, settle, p) end
    if s.on and running() and s.quest ~= DP.QuestUnit(p) then guard(p, settle, p) end
end

-- Daylight UI placed the faction crest by its name again: back left of a standing rail.
local function onFaction(p)
    local s = states[p]
    if not (s and s.on and s.factionBy) or s.placing or s.refused or not running() then return end
    guard(p, placeFaction, s)
end

-- Daylight UI laid the plate out: a drawn plate whose size changed on the same mob (the target's size,
-- the other plates', a threat state's) eases from the size it had. Daylight UI sets a new size in one
-- step, since a scale of the plate costs a whole layout each time. The client's own animation
-- stretches what is drawn and lays nothing out.
local function onLaid(p)
    onCheck(p)
    local s = states[p]
    if not (s and s.on and running()) then return end
    local w, h = DP.Zoomed(p)
    if not w then return end
    local was = s.sized
    local unit, w0, h0 = was.unit, was.w, was.h
    was.unit, was.w, was.h = s.unit, w, h
    if w0 and not secret(unit) and not secret(s.unit) and unit == s.unit and (w0 ~= w or h0 ~= h) then
        ns.Passage.Size(p, w0 / w, h0 / h)
    end
end

local function onStack(p)
    local s = states[p]
    if s then fitStack(s, true) end
end

local HANDLERS = { PlaceStack = onStack, UpdateFriendly = onCheck, Layout = onLaid, UpdateTarget = onTarget,
    UpdateDragon = onRank, PlaceSpots = onSpots, UpdateHealth = onHealth, UpdateQuest = onQuest,
    PlaceFaction = onFaction }

-- Hooks every Daylight UI Plate function PenUltimate UI follows, once each; tried again on each
-- paint until the Nameplates module is there.
local function hookAll()
    for _, name in ipairs(DP.HOOKS) do
        if not hooked[name] then hooked[name] = DP.Hook(name, HANDLERS[name]) == true end
    end
    skinHooks = hooked.UpdateFriendly and hooked.Layout and hooked.UpdateTarget or false
    railHooks = hooked.UpdateDragon and hooked.PlaceSpots or false
    DP.LayFresh(function(p) return running() and Plates.Drawn(p) end)
    ns.PlateAuras.Follow()
    ns.PlateCast.Follow()
end

local function paint(frame, parts)
    Plates.Stats.paints = Plates.Stats.paints + 1
    if not running() then
        local s = states[frame]
        if s and owes(s) then guard(frame, release, s) end
        return
    end
    if not (skinHooks and railHooks) then hookAll() end
    if type(parts) == "table" then seen[frame] = parts end
    guard(frame, settle, frame)
end
Plates.Paint = paint

-- Daylight UI let the plate's unit go: the lifecycle ends, and the skin is undone while Daylight
-- UI's own test finds the plate usable, the test under which Daylight UI reuses it.
local function onRemoved(frame)
    seen[frame], barred[frame] = nil, nil
    local s = states[frame]
    if not s then return end
    s.sized.unit = nil
    s.ended = true
    ghostHalt(s)
    if owes(s) and DP.Usable(frame) == true then undo(s) end
end

-- Every skin that still owes cleanup the plates' own routes will not reach: a dirty one, and a
-- drawn one that is refused, whose lifecycle ended, or whose plates are off (begin's owed
-- cleanup). Each is undone where Daylight UI's test finds its plate usable. A clean skin costs a
-- field read.
local function finish()
    local on = running()
    for frame, s in pairs(states) do
        if s.dirty or (s.on and (s.refused or s.ended or not on)) then guard(frame, release, s) end
    end
end

-- A painter started or stopped: when the claims on name, level or dragon, or on the health fill
-- or background, changed, every plate settled again. Owed cleanup is finished either way, the
-- plates on or off.
local function onPlugins()
    if running() then
        local now, health = DP.Claimed(), DP.HealthClaimed()
        if now ~= claimed or health ~= healthClaimed then
            claimed, healthClaimed = now, health
            for frame in pairs(seen) do guard(frame, settle, frame) end
        end
    end
    finish()
end

-- Drops the retired Threat as fill check (threatFill) from the plates' settings and both sets.
-- Either saved value becomes the Threat look default, Off (owner, 2026-12-17).
function Plates.Migrate()
    local db = ns.mod and ns.mod.db
    local all = type(db) == "table" and rawget(db, "plates")
    if type(all) ~= "table" then return end
    rawset(all, "threatFill", nil)
    for _, set in ipairs(Plates.SETS) do
        local own = rawget(all, set)
        if type(own) == "table" then rawset(own, "threatFill", nil) end
    end
end

-- Starts or ends the plates as the switches say. Ending releases every plate that owes cleanup,
-- each guarded so one refused plate never stops the rest, then ends the paint. The FrameRemoved
-- listener and the hooks stay for the session, so a skin left owing is undone by the first
-- route that finds its plate usable.
function Plates.Apply()
    Plates.Migrate()
    if Plates.On() then
        if live then return Plates.Repaint() end
        if not watching then watching = Daylight.OnPluginsChanged(onPlugins) == true end
        if not handles.removed then handles.removed = DP.OnRemoved(onRemoved) end
        claimed, healthClaimed = DP.Claimed(), DP.HealthClaimed()
        hookAll()
        live = true
        handles.paint = DP.Paint(paint)
        if not handles.paint then live = false end
        return
    end
    live = false
    for frame, s in pairs(states) do
        if owes(s) then guard(frame, release, s) end
    end
    for frame in pairs(seen) do seen[frame] = nil end
    DP.Off(handles.paint)
    handles.paint = nil
end

-- A plates setting changed: every plate settled and drawn again, and owed cleanup finished, the
-- plates on or off.
function Plates.Repaint()
    stackRun = stackRun + 1
    if running() then
        for frame in pairs(seen) do guard(frame, settle, frame) end
    end
    finish()
end

function Plates.Painting() return handles.paint ~= nil end
Plates.BarBox = function(s) return barBox(s) end

-- The outer edge of drawn skin s's black border along its bottom (above: its top), in units from its
-- bar: the bar, how far right of the bar's left it starts, its width, how far past the bar its
-- outermost line lies, how far the bar holder's own side lies past the bar, and how far the ends lean,
-- across over down. nil when nothing is drawn.
function Plates.Border(s, above)
    local b = s and s.on and s.bodySpec
    local _, _, T = barBox(s)
    if not (b and T and b.h and b.h > 0) then return nil end
    local u, k = s.u, b.scale
    local cut = b.cut * k
    local slope = cut / b.h
    local line, white = b.border, s.keyline
    local far = line.alpha > 0 and math.floor(line.size * k / 2 + 0.5) or 0
    local side = far * math.sqrt(1 + slope * slope)
    local out = far + (white.alpha > 0 and white.size * k or 0)
    local x = above and cut + slope * far - side or -slope * far - side
    return s.bar, x * u, (b.w - cut + 2 * side) * u, out * u, T, slope
end
function Plates.States() return states end

-- Whether PenUltimate UI draws plate frame p now.
function Plates.Drawn(p)
    local s = p and states[p]
    return s ~= nil and s.on == true and not s.refused
end

function Plates.GhostDriver() return easeDriver end
