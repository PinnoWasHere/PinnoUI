local stub = require("stub")
local W = require("target_world")
local clip = require("chat_clip")
local Face = require("rail_face")
local mob, ally, load, retarget = W.mob, W.ally, W.load, W.retarget

-- The Target's rail (Study 090): the level and the name at the top left, outlined in ink or the body's own color, and for a ranked unit the
-- rank's icon in a dark box at the end. It is a name tag, as the Player's is (Construct.TAG): lifted over the body's top line and out
-- past its end.

local REF = 1.2

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function sameColor(a, b, what)
    for i = 1, 3 do near(a[i], b[i], (what or "color") .. " [" .. i .. "]", 1e-4) end
end

-- A tag's px over the body's top line and out past its end, its height h px.
local function tagAt(ns, h)
    local TAG = ns.Construct.TAG
    return math.floor(TAG.lift * h + 0.5), math.floor(TAG.out * h + 0.5)
end

-- The body's and the rail's outlines in the unit's color, as the settings page offers.
local function classEdges(ns)
    ns.Player.Target.Set("border.source", "class")
    ns.Player.Target.Set("rail.border.source", "class")
end

-- A region's screen rect, or nil when it is not placed.
local function rectOf(r)
    local l, rr, t, b = clip.Screen(r)
    if not l then return nil end
    return { l = l, r = rr, t = t, b = b }
end

-- One physical px in screen units on f's frame.
local function px1(ns, f) return ns.Geometry.Px(f.frame, 1) * f.frame:GetEffectiveScale() end

-- The crest as drawn: its rect and its vertex color, or nil when it does not show.
local function crestDrawn(f)
    local c = f.rail.crest
    if not (c and c:IsShown() and f.rail.frame:IsShown()) then return nil end
    return { rect = rectOf(c), color = { c.fill:GetVertexColor() } }
end

-- Whether a two-anchored, unwrapped single-line font string fs shortens its text with an
-- ellipsis: its drawn box narrower than the text's full width. Word wrap off and at most one
-- line make the client end the text in "..." rather than wrap it.
local function ellipsized(fs)
    local r = rectOf(fs)
    local full = fs:GetStringWidth() * fs:GetEffectiveScale()
    return r.r - r.l + 1e-6 < full
end

local function oneLine(fs, what)
    T.falsy(fs:CanWordWrap(), what .. ": word wrap off")
    T.truthy(fs:GetMaxLines() <= 1, what .. ": one line at most")
    T.eq(#(rawget(fs, "__points") or {}), 2, what .. ": two anchors fix its box")
end

-- The last paint of the rail, in last.name.
local function watch(ns)
    local last = {}
    local real = ns.Render.IdentityRailPaint
    ns.Render.IdentityRailPaint = function(rail, o)
        if rail == (ns.Player.Target.Frame() or {}).rail then last.name = o end
        return real(rail, o)
    end
    return last
end

local function painted(ns, unit)
    local last = watch(ns)
    retarget(unit)
    return last, ns.Player.Target.Frame()
end

-- == What the rail draws ==

T.test("target rails: a Normal unit has no icon: level and name, outlined in ink or the body's color", function()
    local _, ns = load({ target = mob() })
    local last, f = painted(ns, mob({ classification = "normal" }))
    local o = last.name
    T.truthy(o, "the rail painted")
    T.truthy(f.rail.frame:IsShown())
    T.falsy(crestDrawn(f), "no icon")
    T.isnil(o.g.last, "no box")
    T.falsy(f.rail.tag.line and f.rail.tag.line.on, "no light line")
    T.eq(stub.Text(f.rail.level), "58")
    T.eq(stub.Text(f.rail.name), "Dark Iron Sapper")
    local IR = ns.Style.IDENTITY_RAIL
    T.isnil(o.g.divider, "no divider: the level's box parts them")
    sameColor(o.name.ink, IR.ink, "the name in ink")
    local m = f.material
    sameColor(o.housing.border.color, IR.border.color, "the outline in ink")
    sameColor(o.housing.border.color, m.border.color, "as the body's")
    sameColor(o.housing.glow.color, m.bloom.color, "the glow the body's bloom color")
    T.eq(o.housing.border.size, IR.border.size, "the rail's own border size")
    near(o.housing.glow.alpha, IR.glow.alpha, "the rail's glow")
    T.eq(f.railBox.l, -select(2, tagAt(ns, f.railBox.geo.h)), "out past the body's square left end")
    ns.Player.Target.Set("rail.divider.size", 1)
    T.truthy(last.name.g.divider, "a divider with a size")
    classEdges(ns)
    sameColor(last.name.housing.border.color, f.material.border.color, "set to the class: the body's border color")
    sameColor(last.name.housing.border.color, ns.Style.COMIC.reactions.HOSTILE[1], "hostile")
end)

local RANKS = { { "elite", "ffcf49", "elite" }, { "rare", "c3cfde", "rare" }, { "rareelite", "c3cfde", "rareElite" }, { "worldboss", "f0453f", "boss" } }

for _, r in ipairs(RANKS) do
    T.test("target rails: " .. r[3] .. ": its icon in a dark box at the end of the name, inside one outline", function()
        local _, ns = load({ target = mob() })
        local last, f = painted(ns, mob({ classification = r[1], level = r[1] == "worldboss" and -1 or 58 }))
        local k, u, C = f.px.k / REF, px1(ns, f), ns.Style.RANK_CREST
        local o, tag = last.name, f.rail.tag
        T.eq(stub.Text(f.rail.name), "Dark Iron Sapper")

        -- The icon: square at its set size, in the rank's ink, clear of the name and inside the tag's end.

        local c, rr = crestDrawn(f), Face.rect(ns, f, f.rail)
        T.truthy(c, "the icon drawn")
        T.eq(f.rail.crest.icon, r[3])
        sameColor(c.color, ns.Palette.Of(ns.Style.Hex(r[2])), "its color")
        local size = math.floor(C.size * k + 0.5)
        near((c.rect.r - c.rect.l) / u, size, "its width")
        near((c.rect.t - c.rect.b) / u, size, "its height")
        T.truthy(c.rect.l >= rectOf(f.rail.name).r, "after the name")
        T.truthy(c.rect.r <= rr.r and c.rect.t <= rr.t + 1e-6 and c.rect.b >= rr.b - 1e-6, "inside the tag")

        -- Its box in the nameplates' dark color, and the light line outside the outline.

        T.truthy(tag.last.fill:IsShown(), "the box drawn")
        sameColor({ tag.last.fill:GetVertexColor() }, ns.Style.PLATES.crest.well.color, "as a nameplate's")
        T.truthy(tag.line.on and tag.line.quads[1]:IsShown() and tag.line.quads[2]:IsShown(), "the line along the top and the end")
        T.falsy(tag.line.quads[3]:IsShown() or tag.line.quads[4]:IsShown(), "none along the bottom and the body's end")
        sameColor({ tag.line.quads[1]:GetVertexColor() }, C.line.color, "the line's color")

        -- The outline is the body's at every rank.

        sameColor(o.housing.border.color, f.material.border.color, "the body's border color")
        near(Face.cut(f.rail), ns.Player.Target.Store()["rail.cut"], "the rail's own angle", 1e-9)
        T.eq(table.concat(stub.errors, "\n"), "")
    end)
end

T.test("target rails: a friendly NPC with no rank has no icon and is edged friendly", function()
    local _, ns = load({ target = mob() })
    local last, f = painted(ns, mob({ reaction = 5, name = "Smokey LaRue" }))
    T.falsy(crestDrawn(f))
    T.eq(stub.Text(f.rail.name), "Smokey LaRue")
    classEdges(ns)
    sameColor(last.name.housing.border.color, ns.Style.COMIC.reactions.FRIENDLY[1], "friendly")
end)

T.test("target rails: at Normal rank the rail's edge is the body's border color for a class, hostile, neutral, friendly and tapped unit", function()
    local _, ns = load({ target = mob() })
    classEdges(ns)
    local R = ns.Style.COMIC.reactions
    for _, c in ipairs({
        { ally({ class = "SHAMAN" }), ns.Style.M028.classes.SHAMAN[1], "a Shaman player" },
        { mob({ reaction = 2 }), R.HOSTILE[1], "hostile" },
        { mob({ reaction = 4 }), R.NEUTRAL[1], "neutral" },
        { mob({ reaction = 5 }), R.FRIENDLY[1], "friendly" },
        { mob({ reaction = 2, tapped = true }), nil, "tapped" },
    }) do
        local last, f = painted(ns, c[1])
        local h = last.name.housing
        sameColor(h.border.color, f.material.border.color, c[3] .. ": the body's border")
        sameColor(h.glow.color, f.material.bloom.color, c[3] .. ": the body's bloom")
        if c[2] then sameColor(h.border.color, c[2], c[3]) end
        T.falsy(crestDrawn(f), c[3] .. ": no icon")
    end
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == The join ==

-- A rail's face rect and the body's, and one physical px in screen units.
local function rects(ns, f, rail)
    local hl, hr, ht, hb = clip.Screen(f.health)
    return Face.rect(ns, f, rail), { l = hl, r = hr, t = ht, b = hb }, Face.unit(ns, f)
end

for _, scale in ipairs({ 1, 0.64, 0.5333 }) do
    T.test(("target rails: at UI scale %s the rail stands on the body's border, lifted over its top line"):format(scale), function()
        local _, ns = load({ target = mob({ classification = "elite" }), before = function() stub.SetScreen(5120, 1440, scale) end })
        local last, f = painted(ns, mob({ classification = "elite" }))
        local L = f.health:GetFrameLevel()
        local rail, o = f.rail, last.name
        local rr, body, unit = rects(ns, f, rail)
        T.truthy(rr.l, "placed")
        local lift, out = tagAt(ns, o.g.h)
        near(rr.b, body.t + lift * unit, "lifted over the body's top line", unit)
        T.truthy(rr.l >= body.l - (out + 1) * unit and rr.r <= body.r + unit, "out past the body's near end alone")

        -- The rail stands on the body's border, under the body's texts, its glow behind the bar.

        T.truthy(o.housing.border.alpha > 0, "its stroke draws")
        T.truthy(rail.tag.ink.on and rail.tag.ink.quads[1]:IsShown(), "its outline shows")
        local border, texts = f.health.material.view.layer:GetFrameLevel(), f.text.layer:GetFrameLevel()
        for _, part in ipairs({ rail.frame, rail.housing.view.layer, rail.layer }) do
            local lv = part:GetFrameLevel()
            T.truthy(lv > border and lv < texts, "over the body's border, under its texts")
        end
        if rail.housing.under then T.truthy(rail.housing.under:GetFrameLevel() < L, "its glow behind the bar") end
        local u = px1(ns, f)
        near(clip.Screen(f.rail.frame), select(1, clip.Screen(f.health)) - select(2, tagAt(ns, last.name.g.h)) * u,
            "out past the body's left end", u)
        T.eq(table.concat(stub.errors, "\n"), "")
    end)
end

T.test("target rails: a thicker body border leaves the rail's own outline and its place", function()
    local _, ns = load({ target = mob({ classification = "rare" }) })
    local inst = ns.Player.Target
    local f = inst.Frame()
    local key, was = f.rail.tag.ink.key, Face.rect(ns, f, f.rail)
    local size = inst.Store()["border.size"] + 1.5
    inst.Set("border.size", size)
    T.eq(f.material.border.size, size)
    T.truthy(f.rail.tag.ink.on, "its outline drawn")
    T.eq(f.rail.tag.ink.key, key, "its outline as before")
    local rr = Face.rect(ns, f, f.rail)
    for _, s in ipairs({ "l", "r", "t", "b" }) do near(rr[s], was[s], "its place: " .. s) end
end)

-- == The narrow body ==

T.test("target rails: at every body width and icon size the level, the name and the icon draw, the rail at its own width", function()
    local long = mob({ classification = "rareelite", name = "Overlord Mok'Morokk the Unyielding" })
    local _, ns = load({ target = long })
    local inst = ns.Player.Target
    retarget(long)
    local bad = {}
    for _, size in ipairs({ 18, 26, 60 }) do
        inst.Set("rail.crest.size", size)
        local wide
        for w = 368, 40, -1 do
            T.truthy(inst.Set("w", w), "width " .. w)
            local f = inst.Frame()
            local fs = f.rail.name
            oneLine(fs, "the name")
            if not (crestDrawn(f) and fs:IsShown() and ellipsized(fs) and f.rail.level:IsShown()) then
                bad[#bad + 1] = ("crest %d, width %d: a part is missing"):format(size, w)
            end
            local rr = Face.rect(ns, f, f.rail)
            wide = wide or rr.r - rr.l
            if math.abs(rr.r - rr.l - wide) > 1e-3 then bad[#bad + 1] = ("crest %d, width %d: %.3f wide, %.3f at 368"):format(size, w, rr.r - rr.l, wide) end
        end
        inst.Reset("w")
    end
    T.eq(table.concat(bad, "\n"), "")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("target rails: with the icon off a ranked unit's rail is a Normal one's", function()
    local _, ns = load({ target = mob() })
    local f = ns.Player.Target.Frame()
    local r0 = Face.rect(ns, f, f.rail)
    retarget(mob({ classification = "elite" }))
    T.truthy(Face.rect(ns, f, f.rail).r > r0.r, "the box widens the rail")
    ns.Player.Target.Set("rail.crest.on", false)
    T.falsy(crestDrawn(f), "no icon")
    T.falsy(f.rail.tag.last.fill:IsShown() or f.rail.tag.line.on, "no box and no line")
    near(Face.rect(ns, f, f.rail).r, r0.r, "its width")
end)

-- == A name the client keeps secret (every mob's in a dungeon) ==

-- Where the tag's right end is on screen when the unseen bar holds value v, its fill put where the client puts it.
local function hiddenEnd(f, v)
    local fit = f.rail.fit
    local lo, hi = fit:GetMinMaxValues()
    local l, r = clip.Screen(fit)
    local fill = l + (r - l) * math.max(0, math.min(1, (v - lo) / (hi - lo)))
    local points = rawget(f.rail.span, "__points")
    local last = points[#points]
    T.eq(last[2], fit:GetStatusBarTexture(), "the tag's end hangs on the bar's fill")
    return fill + last[4] * f.rail.span:GetEffectiveScale()
end

T.test("target rails: a secret name is shown whole, its width goes only to a bar, and the tag ends where a plain one's would", function()
    local name = "Khaelyn"
    local _, ns = load({ target = mob({ classification = "elite", name = name }) })
    local _, f = painted(ns, mob({ classification = "elite", name = name }))
    local want = Face.rect(ns, f, f.rail).r
    T.eq(f.rail.body, f.rail.frame, "a plain name's tag is its frame's")

    local measured = {}
    for _, fn in ipairs({ "RailWidth", "TextWidth" }) do
        local real = ns.Render[fn]
        ns.Render[fn] = function(a, b, c, d, s, ...)
            if issecretvalue(s) then measured[#measured + 1] = fn end
            return real(a, b, c, d, s, ...)
        end
    end
    painted(ns, mob({ classification = "elite", name = stub.Secret(name) }))
    T.eq(stub.Plain(stub.Text(f.rail.name)), name, "the name whole")
    T.eq(#measured, 0, "no secret measured into the layout")
    oneLine(f.rail.name, "the secret name")
    T.eq(f.rail.tag.ink.at, f.rail.span, "the outline is drawn over the region that follows the name")
    T.eq(select(2, f.rail.tag.last.box:GetPoint(1)), f.rail.span, "and the box")
    T.eq(select(2, f.rail.crest:GetPoint(1)), f.rail.tag.last.box, "with the icon in it")
    T.truthy(f.rail.crest:IsShown())

    -- The fake game draws 7 units a letter; it answers a secret's width with a fixed one.

    T.truthy(issecretvalue(f.rail.fit:GetValue()), "the bar holds the game's own answer")
    near(hiddenEnd(f, 7 * #name), want, "its end beside the plain name's", 2 * px1(ns, f))

    painted(ns, mob({ classification = "elite", name = name }))
    T.eq(f.rail.body, f.rail.frame, "a plain name again")
    T.falsy(f.rail.fit:IsShown(), "the bar put away")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == Repaint on events ==

T.test("target rails: each event repaints what it changes", function()
    local _, ns = load({ target = mob() })
    classEdges(ns)
    local last = watch(ns)
    local f = ns.Player.Target.Frame()
    local u = stub.units.target

    u.name = "Gnoll Mystic"
    stub.FireEvent("UNIT_NAME_UPDATE", "target")
    T.eq(stub.Text(f.rail.name), "Gnoll Mystic", "a name change")

    u.reaction = 4
    stub.FireEvent("UNIT_FACTION", "target")
    sameColor(last.name.housing.border.color, ns.Style.COMIC.reactions.NEUTRAL[1], "a faction change")

    u.tapped = true
    stub.FireEvent("UNIT_FLAGS", "target")
    sameColor(last.name.housing.border.color, f.material.border.color, "a tap: the body's tapped border")

    u.level = 61
    stub.FireEvent("UNIT_LEVEL", "target")
    T.eq(stub.Text(f.rail.level), "61", "a level change")

    u.classification = "rare"
    stub.FireEvent("UNIT_CLASSIFICATION_CHANGED", "target")
    T.truthy(crestDrawn(f), "a classification change brings the icon")
    T.eq(f.rail.crest.icon, "rare")

    retarget(mob({ name = "Murloc", classification = "normal" }))
    T.eq(stub.Text(f.rail.name), "Murloc", "a target change")
    T.falsy(crestDrawn(f), "and the icon goes with the rank")
    retarget(nil)
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == Level, secret classification ==

T.test("target rails: the level: plain in its nameplate's color, a secret one whole, under 1 the skull in its place", function()
    local _, ns = load({ target = mob({ level = 58 }) })
    local last, f = painted(ns, mob({ level = 58 }))
    local want = ns.Style.LevelTone(58, ns.Daylight.LevelColor("target", 58))
    if want then
        sameColor(last.name.box.color, want, "how hard it is, on its box")
        sameColor(last.name.level.ink, ns.Style.IDENTITY_RAIL.ink, "the number in ink over it")
        ns.Player.Target.Set("rail.box.on", false)
        sameColor(last.name.level.ink, want, "with no box, the number in that color")
        ns.Player.Target.Set("rail.box.on", true)
    end
    last, f = painted(ns, mob({ level = stub.Secret(61) }))
    T.eq(stub.Plain(stub.Text(f.rail.level)), "61", "a secret level goes whole to its text")
    last, f = painted(ns, mob({ level = -1, classification = "worldboss" }))
    T.truthy(last.name.skull, "the skull for a level below 1")
    T.eq(last.name.skull.icon, "skull")
    sameColor(last.name.skull.color, ns.Style.COMIC.paper, "paper on the level's box")
    T.truthy(f.rail.skull and f.rail.skull:IsShown())
    T.falsy(f.rail.level:IsShown(), "in the level number's place")
    local px, rail, mark = last.name.level.px, rectOf(f.rail.frame), rectOf(f.rail.skull)
    local tall = (mark.t - mark.b) / px1(ns, f)
    near(tall, last.name.skull.size, "drawn at its size", 1e-3)
    T.truthy(tall >= 1.15 * px, "the skull " .. tall .. " px stands out like a level " .. px .. " px")
    T.truthy(select(2, ns.Media.Icon("skull", last.name.skull.size)) == last.name.skull.size, "at a size it has a file for")
    T.truthy(mark.t <= rail.t and mark.b >= rail.b and mark.l >= rail.l, "inside its box")
    last, f = painted(ns, mob({ level = 12 }))
    T.falsy(f.rail.skull:IsShown(), "gone for a plain level")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("target rails: a boss the game calls elite, with its level hidden, has the boss's icon", function()
    local _, ns = load({ target = mob() })
    local _, f = painted(ns, mob({ level = -1, classification = "elite" }))
    T.eq(ns.Player.Target.Rank(), "boss")
    T.eq(f.rail.crest.icon, "boss")
    painted(ns, mob({ level = 61, classification = "elite" }))
    T.eq(ns.Player.Target.Rank(), "elite", "an elite whose level shows stays one")
    painted(ns, mob({ level = stub.Secret(-1), classification = "elite" }))
    T.eq(ns.Player.Target.Rank(), "elite", "a secret level is not read")
    painted(ns, mob({ level = stub.Secret(-1), classification = "elite", boss = true }))
    T.eq(ns.Player.Target.Rank(), "boss", "with it secret, the game's own word for a boss")
    painted(ns, mob({ level = stub.Secret(-1), classification = stub.Secret("elite"), boss = true }))
    T.eq(ns.Player.Target.Rank(), "boss", "the classification secret too")
    T.eq(ns.Style.RankOf("target"), "boss", "the same for a caller with no reader")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("target rails: a player far above you is no boss, and one the game hides as a player is not taken for one", function()
    local _, ns = load({ target = mob() })
    local function enemy(o)
        local u = mob(o)
        u.isPlayer = true
        return u
    end
    local last, f = painted(ns, enemy({ level = -1 }))
    T.isnil(ns.Player.Target.Rank(), "level -1")
    T.falsy(crestDrawn(f))
    T.truthy(last.name.skull, "the hidden level is still the skull")
    painted(ns, enemy({ level = stub.Secret(-1) }))
    T.isnil(ns.Player.Target.Rank(), "a secret level")

    local real = _G.UnitIsPlayer
    _G.UnitIsPlayer = function(u) return stub.Secret(real(u)) end
    table.insert(stub.onReset, function() _G.UnitIsPlayer = real end)
    stub.units.target = enemy({ level = -1 })
    T.isnil(ns.Style.RankOf("target"), "hidden, a player")
    stub.units.target = mob({ level = -1, classification = "elite", boss = true })
    T.eq(ns.Style.RankOf("target"), "boss", "hidden, a boss by the game's own word")
    _G.UnitIsPlayer = real
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("target rails: a secret classification draws no icon", function()
    local _, ns = load({ target = mob() })
    local _, f = painted(ns, mob({ classification = stub.Secret("elite") }))
    T.isnil(ns.Player.Target.Rank())
    T.falsy(crestDrawn(f))
    T.truthy(f.rail.frame:IsShown())
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("target rails: every status icon ships at every size, a tinted one with its three tones", function()
    local _, ns = load({ on = false })
    local function side(file)
        local fh = io.open((file:gsub("^Interface\\AddOns\\PenUltimateUI\\", stub.PLUGIN_DIR):gsub("\\", "/")), "rb")
        if not T.truthy(fh, "ships: " .. file) and not fh then return end
        local head = fh:read(18)
        fh:close()
        return head:byte(13) + head:byte(14) * 256
    end
    for key, name in pairs(ns.Media.ICONS) do
        for n, canvas in pairs(ns.Media.ICON_SIZES) do
            for _, bare in ipairs({ false, true }) do
                local file, px, wide, tints = ns.Media.Icon(key, n, bare)
                T.eq(px, n, key)
                T.eq(side(file), canvas, file)
                T.eq(wide, canvas)
                T.eq(tints ~= nil, ns.Media.ICON_TINTED[name] == true, key .. ": its tones")
                for _, part in ipairs(tints and { "fill", "light", "dark" } or {}) do T.eq(side(tints[part]), canvas, tints[part]) end
            end
        end
    end
    T.eq(select(2, ns.Media.Icon("leader", 21)), 24, "never drawn larger than it is")
    T.eq(select(2, ns.Media.Icon("leader", 40)), 64)
end)

-- == Status icons ==

T.test("target rails: the leader and PvP icons sit mirrored beside the body, clear of the rail", function()
    local _, ns = load({ target = mob({ classification = "rareelite" }) })
    stub.units.target.leader, stub.units.target.pvp = true, true
    local inst = ns.Player.Target
    inst.Set("showLeader", true)
    inst.Set("showPvP", true)
    stub.FireEvent("PARTY_LEADER_CHANGED")
    local f = inst.Frame()
    local s = f.status
    local _, body = rects(ns, f, f.rail)
    local function apart(a, b) return a.r <= b.l or b.r <= a.l or a.t <= b.b or b.t <= a.b end
    for _, key in ipairs({ "leader", "pvp" }) do
        T.truthy(s.icons[key]:IsShown(), key .. " shown")
    end
    local leader, pvp = rectOf(s.icons.leader), rectOf(s.icons.pvp)
    T.truthy(leader.l >= body.r, "the leader outside the body's right end")
    T.truthy(pvp.r <= body.l, "the PvP flag outside its left end")
    local rr = Face.rect(ns, f, f.rail)
    T.truthy(apart(leader, rr) and apart(pvp, rr), "clear of the rail")
end)

-- == A fight ==

T.test("target rails: in a fight with enforcement on, rank, name and width changes touch nothing protected", function()
    local _, ns = load({ target = mob() })
    local inst = ns.Player.Target
    local W0 = inst.Frame().px.W
    stub.secure = true
    stub.EnterCombat()
    for i, step in ipairs({
        function() retarget(mob({ classification = "rareelite", name = "Overlord Mok'Morokk the Unyielding" })) end,
        function() stub.units.target.classification = "normal"; stub.FireEvent("UNIT_CLASSIFICATION_CHANGED", "target") end,
        function() stub.units.target.reaction = 5; stub.FireEvent("UNIT_FACTION", "target") end,
        function() inst.Set("rail.crest.size", 24) end,
        function() retarget(mob({ name = stub.Secret("Hidden") , classification = "elite" })) end,
        function() inst.Set("w", 200) end,
        function() inst.Set("health.cut", 16) end,
    }) do
        local ok, err = pcall(step)
        T.truthy(ok, "step " .. i .. ": " .. tostring(err))
    end

    -- The width waits for the fight's end, as the button's size is protected.

    local f = inst.Frame()
    near(f.px.W, W0, "the body keeps its width in the fight", 1e-6)
    T.truthy(crestDrawn(f), "the icon drawn in the fight")
    stub.LeaveCombat()
    stub.secure = false
    near(f.px.W, 200 * f.px.k, "the width after the fight", 1e-6)
    T.eq(table.concat(stub.errors, "\n"), "")
end)
