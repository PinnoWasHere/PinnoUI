local stub = require("stub")
local W = require("target_world")
local clip = require("chat_clip")
local Face = require("rail_face")
local mob, ally, load, retarget = W.mob, W.ally, W.load, W.retarget

-- The Target's two rails (owner, 2026-12-14, D10; docs/tasks/p1-target-rail-two.yaml): the name
-- rail at the top left (level, name) outlined in ink or the body's own color, and the rank rail
-- at the top right (the rank word and crest) in the rank's edge. Both are name tags behind the
-- body, as the Player's is (Construct.TAG): lifted over its top line and out past its ends.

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

-- The body's and the name rail's outlines in the unit's color, as the settings page offers.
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

-- The crest as drawn: shown, its rect and its vertex color.
local function crestDrawn(f)
    local c = f.rankRail.crest
    if not (c and c:IsShown() and f.rankRail.frame:IsShown()) then return nil end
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

-- The last paint of each rail.
local function watch(ns)
    local last = {}
    local real = ns.Render.IdentityRailPaint
    ns.Render.IdentityRailPaint = function(rail, o)
        local f = ns.Player.Target.Frame() or {}
        if rail == f.rail then last.name = o elseif rail == f.rankRail then last.rank = o end
        return real(rail, o)
    end
    return last
end

local function painted(ns, unit)
    local last = watch(ns)
    retarget(unit)
    return last, ns.Player.Target.Frame()
end

-- == Which rails draw ==

T.test("target rails: a Normal unit draws the name rail only: level and name, outlined in ink or the body's color", function()
    local _, ns = load({ target = mob() })
    local last, f = painted(ns, mob({ classification = "normal" }))
    local o = last.name
    T.truthy(o, "the name rail painted")
    T.truthy(f.rail.frame:IsShown())
    T.falsy(f.rankRail.frame:IsShown(), "no rank rail")
    T.isnil(f.rankBox)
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

local RANKS = {
    { "elite", "ELITE", "ffcf49", "e7c47c", "elite" },
    { "rare", "RARE", "c3cfde", "d6e0e9", "rare" },
    { "rareelite", "RARE ELITE", "c3cfde", "e7c47c", "rareElite" },
    { "worldboss", "BOSS", "f0453f", "ff9872", "boss" },
}

for _, r in ipairs(RANKS) do
    T.test("target rails: " .. r[2] .. ": both rails; the rank rail's word, ink, edge, glow and crest at the right", function()
        local _, ns = load({ target = mob() })
        local last, f = painted(ns, mob({ classification = r[1], level = r[1] == "worldboss" and -1 or 58 }))
        local k = f.px.k / REF
        local o = last.rank
        T.truthy(f.rail.frame:IsShown() and f.rankRail.frame:IsShown(), "both rails")
        T.eq(stub.Text(f.rankRail.name), r[2], "the rank word")
        T.eq(stub.Text(f.rankRail.level), "", "no level on the rank rail")
        sameColor(o.name.ink, ns.Style.Hex(r[3]), "label ink")
        near(o.name.px, 10 * k, "10 px label")
        sameColor(o.housing.border.color, ns.Style.Hex(r[4]), "rank edge")
        sameColor(o.housing.glow.color, ns.Style.Hex(r[4]), "rank glow")
        near(o.housing.glow.alpha, ns.Style.IDENTITY_RAIL.glow.alpha, "glow")
        T.isnil(o.g.divider, "no divider on the rank rail")
        near(o.g.name.l, math.floor(ns.Style.IDENTITY_RAIL.level.x * k + 0.5), "the word at the level's place", 1)
        T.truthy(f.rankRail.name:IsShown(), "the rank word drawn")

        -- The crest as drawn: a 26 px square at the rail's top, ending where the bevel starts,
        -- in the rank's ink.

        local c = crestDrawn(f)
        T.truthy(c, "the crest drawn")
        local u, rr = px1(ns, f), Face.rect(ns, f, f.rankRail)
        near((c.rect.r - c.rect.l) / u, math.floor(26 * k + 0.5), "26 px wide", 1e-6)
        near((c.rect.t - c.rect.b) / u, math.floor(26 * k + 0.5), "26 px tall", 1e-6)
        near(c.rect.t, rr.t, "at the rail's top", 1e-6)
        near(c.rect.r, rr.r - math.floor(Face.cut(f.rankRail) * k + 0.5) * u, "ending where the bevel starts", 1e-6)
        T.eq(f.rankRail.crest.icon, r[5])
        sameColor(c.color, ns.Style.Hex(r[3]), "crest tint")

        -- The rank rail's free end leans in from the top of the body's bevel, and its bevel is its own.

        local cut = f.values.mat.cut
        local _, out = tagAt(ns, o.g.h)
        near(f.rankBox.r, f.px.W - math.floor(cut * k + 0.5) - out, "ends in from the body's bevel top", 1e-9)
        near(Face.cut(f.rankRail), ns.Player.Target.Store()["rail.cut"], "the rail's own angle", 1e-9)

        -- The name rail keeps the body's color; the two rails do not meet.

        sameColor(last.name.housing.border.color, f.material.border.color, "the name rail in the body's color")
        T.truthy(Face.rect(ns, f, f.rail).r + math.floor(8 * k + 0.5) * u <= rr.l + 1e-6, "the gap between the rails")
        T.eq(table.concat(stub.errors, "\n"), "")
    end)
end

T.test("target rails: a friendly NPC with no rank draws the name rail only, edged friendly", function()
    local _, ns = load({ target = mob() })
    local last, f = painted(ns, mob({ reaction = 5, name = "Smokey LaRue" }))
    T.falsy(f.rankRail.frame:IsShown())
    T.eq(stub.Text(f.rail.name), "Smokey LaRue")
    classEdges(ns)
    sameColor(last.name.housing.border.color, ns.Style.COMIC.reactions.FRIENDLY[1], "friendly")
end)

T.test("target rails: at Normal rank the name rail's edge is the body's border color for a class, hostile, neutral, friendly and tapped unit", function()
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
        T.falsy(f.rankRail.frame:IsShown(), c[3] .. ": no rank rail")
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
    T.test(("target rails: at UI scale %s both rails stand on the body's border, lifted over its top line"):format(scale), function()
        local _, ns = load({ target = mob({ classification = "elite" }), before = function() stub.SetScreen(5120, 1440, scale) end })
        local last, f = painted(ns, mob({ classification = "elite" }))
        local L = f.health:GetFrameLevel()
        for _, it in ipairs({ { f.rail, last.name, "name rail" }, { f.rankRail, last.rank, "rank rail" } }) do
            local rail, o, what = it[1], it[2], it[3]
            local rr, body, unit = rects(ns, f, rail)
            T.truthy(rr.l, what .. ": placed")
            local lift, out = tagAt(ns, o.g.h)
            near(rr.b, body.t + lift * unit, what .. ": lifted over the body's top line", unit)
            T.truthy(rr.l >= body.l - (out + 1) * unit and rr.r <= body.r + unit, what .. ": out past the body's near end alone")

            -- The rail stands on the body's border, under the body's texts, its glow behind the bar.

            T.truthy(o.housing.border.alpha > 0, what .. ": its stroke draws")
            T.truthy(rail.tag.ink.on and rail.tag.ink.quads[1]:IsShown(), what .. ": its outline shows")
            local border, texts = f.health.material.view.layer:GetFrameLevel(), f.text.layer:GetFrameLevel()
            for _, part in ipairs({ rail.frame, rail.housing.view.layer, rail.layer }) do
                local lv = part:GetFrameLevel()
                T.truthy(lv > border and lv < texts, what .. ": over the body's border, under its texts")
            end
            if rail.housing.under then T.truthy(rail.housing.under:GetFrameLevel() < L, what .. ": its glow behind the bar") end
        end
        local u = px1(ns, f)
        near(clip.Screen(f.rail.frame), select(1, clip.Screen(f.health)) - select(2, tagAt(ns, last.name.g.h)) * u,
            "the name rail out past the body's left end", u)
        T.eq(table.concat(stub.errors, "\n"), "")
    end)
end

T.test("target rails: a thicker body border leaves both rails' own outlines and their place", function()
    local _, ns = load({ target = mob({ classification = "rare" }) })
    local inst = ns.Player.Target
    local f = inst.Frame()
    local rails, was = { f.rail, f.rankRail }, {}
    for i, rail in ipairs(rails) do was[i] = { rail.tag.ink.key, Face.rect(ns, f, rail) } end
    local size = inst.Store()["border.size"] + 1.5
    inst.Set("border.size", size)
    T.eq(f.material.border.size, size)
    for i, rail in ipairs(rails) do
        T.truthy(rail.tag.ink.on, "its outline drawn")
        T.eq(rail.tag.ink.key, was[i][1], "its outline as before")
        local rr = Face.rect(ns, f, rail)
        for _, s in ipairs({ "l", "r", "t", "b" }) do near(rr[s], was[i][2][s], "its place: " .. s) end
    end
end)

-- == The narrow body ==

-- What the rails draw, read from the drawn objects: "crest" and "label" on the rank rail;
-- "name" (or "name..." when its box ends it in an ellipsis) and "level" on the name rail.
local function drawn(ns)
    local f = ns.Player.Target.Frame()
    local parts = {}
    if f.rankRail.frame:IsShown() then
        if crestDrawn(f) then parts[#parts + 1] = "crest" end
        if f.rankRail.name:IsShown() and (stub.Text(f.rankRail.name) or "") ~= "" then parts[#parts + 1] = "label" end
    end
    if f.rail.frame:IsShown() then
        local fs = f.rail.name
        if fs:IsShown() and (stub.Text(fs) or "") ~= "" then
            oneLine(fs, "the name")
            parts[#parts + 1] = ellipsized(fs) and "name..." or "name"
        end
        if f.rail.level:IsShown() then parts[#parts + 1] = "level" end
    end
    return #parts > 0 and table.concat(parts, " ") or "none"
end

T.test("target rails: at every width both rails draw as set; on a narrow body they overlap and run past it", function()
    local long = mob({ classification = "rareelite", name = "Overlord Mok'Morokk the Unyielding" })
    local _, ns = load({ target = long })
    local inst = ns.Player.Target
    retarget(long)
    local bad = {}
    for _, size in ipairs({ 21, 26, 60 }) do
        inst.Set("rail.crest.size", size)
        local width = {}
        for w = 368, 40, -1 do
            T.truthy(inst.Set("w", w), "width " .. w)
            local f = inst.Frame()
            local what = drawn(ns)
            if what ~= "crest label name... level" then
                bad[#bad + 1] = ("crest %d, width %d: drew %s"):format(size, w, what)
            end
            for i, rail in ipairs({ f.rail, f.rankRail }) do
                local rr = Face.rect(ns, f, rail)
                local wide = rr.r - rr.l
                width[i] = width[i] or wide
                if math.abs(wide - width[i]) > 1e-3 then
                    bad[#bad + 1] = ("crest %d, width %d: rail %d %.3f wide, %.3f at 368"):format(size, w, i, wide, width[i])
                end
            end
        end
        inst.Reset("w")
    end
    T.eq(table.concat(bad, "\n"), "", "every part drawn, each rail at its own width")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("target rails: the rank rail stays on a narrow body; with no word and no crest the name rail carries the rank", function()
    local _, ns = load({ target = mob({ classification = "elite" }) })
    local inst = ns.Player.Target
    local last = watch(ns)
    inst.Set("w", 100)
    local f = inst.Frame()
    T.truthy(f.rankRail.frame:IsShown(), "the rank rail drawn at 100")
    inst.Set("rank.label.on", false)
    inst.Set("rail.crest.on", false)
    T.falsy(f.rankRail.frame:IsShown(), "nothing for the rank rail to draw")
    sameColor(last.name.housing.border.color, ns.Style.Hex("e7c47c"), "the Elite edge on the name rail")
    sameColor(last.name.housing.glow.color, ns.Style.Hex("e7c47c"), "and its glow")
end)

T.test("target rails: a secret name goes whole to the rail, is never measured, and takes the room left", function()
    local _, ns = load({ target = mob({ classification = "elite" }) })
    local secretName = stub.Secret("Khaelyn Steelwing")
    local measured = {}
    for _, fn in ipairs({ "RailWidth", "TextWidth" }) do
        local real = ns.Render[fn]
        ns.Render[fn] = function(a, b, c, d, s, ...)
            if issecretvalue(s) then measured[#measured + 1] = fn end
            return real(a, b, c, d, s, ...)
        end
    end
    local _, f = painted(ns, mob({ classification = "elite", name = secretName }))
    T.eq(stub.Plain(stub.Text(f.rail.name)), "Khaelyn Steelwing", "the name whole")
    T.eq(#measured, 0, "no secret measured")
    local k, u = f.px.k / REF, px1(ns, f)
    local fs = f.rail.name
    T.truthy(fs:IsShown(), "the name drawn")
    oneLine(fs, "the secret name")

    -- The name's drawn box runs from its place to the rank rail less the gap and the name
    -- rail's pad and bevel.

    local box, rank = rectOf(fs), Face.rect(ns, f, f.rankRail)
    local IR = ns.Style.IDENTITY_RAIL
    near((box.r - box.l) / u, IR.name.max * k, "the name's box is its widest as set (D14 U4)", 1)
    T.truthy(f.rankRail.frame:IsShown(), "the rank rail stays")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == Repaint on events ==

T.test("target rails: each event repaints the rail it changes", function()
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
    T.truthy(f.rankRail.frame:IsShown(), "a classification change brings the rank rail")
    T.eq(stub.Text(f.rankRail.name), "RARE")

    retarget(mob({ name = "Murloc", classification = "normal" }))
    T.eq(stub.Text(f.rail.name), "Murloc", "a target change")
    T.falsy(f.rankRail.frame:IsShown(), "and the rank rail goes with the rank")
    retarget(nil)
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == Level, secret classification ==

T.test("target rails: the level: plain in Daylight UI's level color, a secret one whole, under 1 the skull in its place", function()
    local _, ns = load({ target = mob({ level = 58 }) })
    local last, f = painted(ns, mob({ level = 58 }))
    local want = ns.Daylight.LevelColor("target", 58)
    if want then
        sameColor(last.name.box.color, want, "Daylight UI's level color on its box")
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
    T.eq(last.name.skull.size, math.floor(last.name.level.px + 0.5))
    last, f = painted(ns, mob({ level = 12 }))
    T.falsy(f.rail.skull:IsShown(), "gone for a plain level")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("target rails: a secret classification draws no rank rail", function()
    local _, ns = load({ target = mob() })
    local _, f = painted(ns, mob({ classification = stub.Secret("elite") }))
    T.isnil(ns.Player.Target.Rank())
    T.falsy(f.rankRail.frame:IsShown())
    T.truthy(f.rail.frame:IsShown())
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("target rails: every status icon ships at every size, a tinted one with its three tones", function()
    local _, ns = load({ on = false })
    local function side(file)
        local fh = io.open((file:gsub("^Interface\\AddOns\\PinnoUI\\", stub.PLUGIN_DIR):gsub("\\", "/")), "rb")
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

T.test("target rails: the leader and PvP icons sit mirrored beside the body, clear of both rails", function()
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
    T.truthy(f.rail.frame:IsShown() and f.rankRail.frame:IsShown(), "a ranked target: both rails")
    for _, rail in ipairs({ f.rail, f.rankRail }) do
        local rr = Face.rect(ns, f, rail)
        T.truthy(apart(leader, rr) and apart(pvp, rr), "clear of the rail")
    end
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
        function() inst.Set("rank.label.size", 14) end,
        function() retarget(mob({ name = stub.Secret("Hidden") , classification = "elite" })) end,
        function() inst.Set("w", 200) end,
        function() inst.Set("health.cut", 16) end,
    }) do
        local ok, err = pcall(step)
        T.truthy(ok, "step " .. i .. ": " .. tostring(err))
    end

    -- The width waits for the fight's end, as the button's size is protected; the rails follow
    -- the body's angle at once, on the layout they have.

    local f = inst.Frame()
    near(f.px.W, W0, "the body keeps its width in the fight", 1e-6)
    near(f.rankBox.r, f.px.W - math.floor(16 * f.px.k / REF + 0.5) - select(2, tagAt(ns, f.rankBox.geo.h)),
        "the rank rail moved with the body's bevel")
    stub.LeaveCombat()
    stub.secure = false
    near(f.px.W, 200 * f.px.k, "the width after the fight", 1e-6)
    T.eq(table.concat(stub.errors, "\n"), "")
end)
