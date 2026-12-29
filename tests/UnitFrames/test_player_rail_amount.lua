local stub = require("stub")
local R = require("rail_profiles")
local load, PROFILES, SCALES, A0 = R.load, R.PROFILES, R.SCALES, R.A0
local apply, collisions = R.apply, R.collisions
local a0Box, span, railSpan, overlaps, stored = R.a0Box, R.span, R.railSpan, R.overlaps, R.stored

local REF = 1.2

-- The amount's offset up that puts it on the rail's rows, from its present place on the bar.
local RAISED = 38 / REF

-- The amount against the identity rail (the owner's ruling, Option A, 2026-12-13; D14 U4): an
-- untouched amount takes the side opposite the rail, on the bar; an alignment and offset saved
-- before the comic look keep the amount's a0eca4d place (Former.lua); the rail's name box keeps its widest as set; where the amount would touch the
-- rail, it moves to just past the rail's inner end by the gap, on its own side, but never past
-- the body's edge, and past that the two overlap. Storage is never written. Also a secret
-- maximum from the start, the narrow body and oversized text.

-- == The amount against the rail ==

-- The amount of a profile saved before the comic look, against its record rec from a0eca4d: on the
-- same line, as far in from its end, or at the present inset when that is further in.
local function keptPlace(ns, P, f, rec, profile, what)
    local x, align, top, px = a0Box(rec, "amount"):match("^([^/]+)/(%u+)/([^/]+)/([^/]+)$")
    local b, k, ascent = f.boxes.amount, f.px.k, ns.Style.UNIT.ascent
    T.eq(b.align, align, what .. ": its end")
    local W0 = profile.w and f.px.W or math.floor(368 * k / REF + 0.5)
    local inset = math.floor(P.TEXT_V2.amount.inset * k / REF + 0.5)
    local was = align == "RIGHT" and W0 - tonumber(x) or tonumber(x)
    T.near(align == "RIGHT" and f.px.W - b.x or b.x, math.max(was, inset), 1, what .. ": as far in from it")
    T.near(b.top + ascent * b.px, tonumber(top) + ascent * tonumber(px), 1, what .. ": on its a0eca4d line")
end

-- Checks the amount under the rail for profile at scale: its a0eca4d place when the
-- player saved an alignment or offset, else opposite the rail; when it had to move, it sits just
-- past the rail's inner end by the gap, on its own side, or at the body's edge, overlapping the
-- rail only there. Storage is never written. Returns the frame.
local function amountCase(profile, scale, what, extra)
    local ns, P, f = load({ scale = scale, unit = extra and extra.unit })
    if extra and extra.flip == false then T.truthy(P.Set("rail.flip", false)) end
    local rec = extra and extra.as and A0[scale .. "|" .. extra.as]
    if rec then
        local saved = {}
        for key, v in pairs(profile) do saved[key] = v end
        ns.Former.Bring({ instances = { player = saved } })
        apply(P, saved)
    else
        apply(P, profile)
    end
    local before = {}
    for k, v in pairs(ns.Layout.Peek("player")) do before[k] = v end
    local k = f.px.k
    T.truthy(f.text.amount:IsShown(), what .. ": the amount shown")
    local flip = P.Settings()["rail.flip"] ~= false
    if stored(profile) then
        if rec then keptPlace(ns, P, f, rec, profile, what) end
    else
        T.eq(f.boxes.amount.align .. "/" .. f.boxes.amount.x, "LEFT/" .. math.floor(P.TEXT_V2.amount.inset * k / REF + 0.5),
            what .. ": untouched, at the start")
    end
    local shift = f.boxes.amount.shift or 0
    local a = span(ns, P, f, "amount")
    local atEdge = a and (flip and a.l < 1 or not flip and a.r > f.px.W - 1)
    local hit = collisions(ns, P, f)
    if hit ~= "" then
        T.eq(hit, "amount/rail", what .. ": only the amount meets the rail")
        T.truthy(shift ~= 0 and atEdge, what .. ": and only once moved to the body's edge")
    end
    if shift ~= 0 and f.railBox and hit == "" and not atEdge then
        local gap = math.floor(ns.Style.IDENTITY_RAIL.name.pad * k / REF + 0.5)
        local out = math.floor(ns.Construct.TAG.out * f.railBox.geo.h + 0.5)
        local clear = flip and f.railBox.l - out - gap - a.r or a.l - f.railBox.r - out - gap
        T.truthy(flip and shift < 0 or not flip and shift > 0, what .. ": moved inward")
        T.truthy(clear >= -1e-6 and clear < 2, what .. ": just past the rail, how far it stands out, and the gap: " .. clear)
    end
    local after = ns.Layout.Peek("player")
    for _, key in ipairs({ "amount.align", "amount.x", "amount.y", "rail.maxWidth" }) do
        T.eq(rawget(after, key), before[key], what .. ": " .. key .. " not written")
    end
    T.eq(#stub.errors, 0, what)
    return ns, P, f
end

T.test("rail profiles: the owner's profile: the rail at the right, no floating name, the amount where it was", function()
    for _, scale in ipairs(SCALES) do
        local what = "owner at " .. scale
        local ns, P, f = amountCase(PROFILES.owner, scale, what, { as = "owner" })
        T.truthy(f.rail.frame:IsShown(), what .. ": the rail")
        T.eq(f.railBox.r, f.px.W + math.floor(ns.Construct.TAG.out * f.railBox.geo.h + 0.5), what .. ": out past the right end")
        T.eq(stub.Text(f.rail.level), "60", what .. ": the level")
        T.eq(stub.Text(f.rail.name), "Pinno", what .. ": the name")
        T.eq(P.Settings()["rail.name.font"], "AsapCondensed700", what .. ": in Asap Condensed 700")
        T.eq(ns.Media.FontFile(P.Settings()["rail.name.font"]), ns.Media.FontFile("AsapCondensed700"), what)
        T.falsy(f.text.name:IsShown(), what .. ": no floating name")
        T.eq(f.boxes.amount.shift or 0, 0, what .. ": the amount not moved")
        local a, p, r = span(ns, P, f, "amount"), span(ns, P, f, "percent"), railSpan(f)
        T.falsy(overlaps(a, p), what .. ": the amount clear of the percent")
        T.falsy(overlaps(a, r) or overlaps(p, r), what .. ": both clear of the rail")
        ns.Workspace.Close()
    end
end)

T.test("rail profiles: an untouched amount stands at the start, opposite the percent, at every width and scale", function()
    for _, scale in ipairs(SCALES) do
        for _, w in ipairs({ 175, 290, 368, 40 }) do
            for _, flip in ipairs({ true, false }) do
                local what = ("untouched w %d at %s %s"):format(w, scale, flip and "flipped" or "unflipped")
                local ns = amountCase({ w = w }, scale, what, { flip = flip })
                ns.Workspace.Close()
            end
        end
    end
end)

T.test("rail profiles: an amount stored on the rail's side keeps its anchor and moves; the name box keeps its widest", function()
    for _, scale in ipairs(SCALES) do
        for _, w in ipairs({ 175, 290, 368 }) do
            local what = ("RIGHT under the flipped rail, w %d at %s"):format(w, scale)
            local ns, _, f = amountCase({ w = w, ["amount.align"] = "RIGHT", ["amount.y"] = RAISED }, scale, what,
                { unit = { name = "Pinnochiothelong" } })
            T.truthy(f.rail.frame:IsShown(), what .. ": the rail draws")
            T.eq(f.boxes.amount.align, "RIGHT", what .. ": on its own side")
            ns.Workspace.Close()
            what = ("LEFT under the unflipped rail, w %d at %s"):format(w, scale)
            ns, _, f = amountCase({ w = w, ["amount.align"] = "LEFT", ["amount.y"] = RAISED }, scale, what,
                { flip = false, unit = { name = "Pinnochiothelong" } })
            T.eq(f.boxes.amount.align, "LEFT", what .. ": on its own side")
            T.truthy((f.boxes.amount.shift or 0) > 0, what .. ": moved past the rail")
            ns.Workspace.Close()
        end
    end

    -- The a0eca4d places of the stored profiles hold under the rail.

    for _, name in ipairs({ "left", "right", "offset", "leftOffset", "nameRight", "bigOffset", "wideRight" }) do
        for _, scale in ipairs(SCALES) do
            local ns = amountCase(PROFILES[name], scale, name .. " at " .. scale, { as = name })
            ns.Workspace.Close()
        end
    end

    -- The name's box is the same with the amount on the rail's rows as off them.

    local ns, P, f = load({ unit = { name = "Pinnochiothelong" } })
    T.truthy(P.Set("amount.align", "RIGHT"))
    T.truthy(P.Set("amount.y", -60))
    local free = f.railBox.r - f.railBox.l
    T.truthy(P.Set("amount.y", RAISED))
    T.truthy(P.Set("amount.x", -150))
    T.eq(f.railBox.r - f.railBox.l, free, "the name box keeps its width beside the amount")
    T.eq(collisions(ns, P, f), "")
end)

T.test("rail profiles: large offsets: an amount off the rail's rows or past its anchored end stays put", function()
    for _, scale in ipairs(SCALES) do
        for _, c in ipairs({
            { p = { ["amount.align"] = "RIGHT", ["amount.y"] = -60 }, what = "below the rail's rows" },
            { p = { ["amount.align"] = "RIGHT", ["amount.y"] = 60 }, what = "above the rail" },
            { p = { ["amount.align"] = "LEFT", ["amount.x"] = 400, ["amount.y"] = RAISED }, what = "past the body's end" },
            { p = { ["amount.align"] = "RIGHT", ["amount.x"] = -280, ["amount.y"] = RAISED }, what = "far toward the start" },
        }) do
            local what = c.what .. " at " .. scale
            local ns, _, f = amountCase(c.p, scale, what)
            if c.what ~= "far toward the start" then T.eq(f.boxes.amount.shift or 0, 0, what .. ": not moved") end
            ns.Workspace.Close()
        end
        local ns, _, f = amountCase({ ["amount.align"] = "LEFT", ["amount.x"] = -300, ["amount.y"] = RAISED }, scale,
            "before the unflipped rail's start at " .. scale, { flip = false })
        T.eq(f.boxes.amount.shift or 0, 0, "not moved")
        ns.Workspace.Close()
    end
end)

-- == A secret maximum from the start ==

-- With secret health and maximum and no plain sample, the amount reserves the widest of its
-- format's forms at stand-in maxima of 8s, so the rail still keeps clear of it.
T.test("rail profiles: secret health and maximum from the start still keep the amount off the rail", function()
    for _, scale in ipairs(SCALES) do
        local ns, P, f = load({ scale = scale, unit = { health = stub.Secret(2624), maxHealth = stub.Secret(3200),
            pct = stub.Secret(82) } })
        T.truthy(issecretvalue(UnitHealthMax("player")), "no plain maximum")
        T.truthy(P.Set("amount.align", "RIGHT"))
        T.truthy(P.Set("amount.y", RAISED))
        T.truthy(P.Set("healthText", "fullmax"))
        stub.FireEvent("UNIT_HEALTH", "player")
        T.eq(f.maxPlain, nil, scale .. ": no plain sample")
        T.truthy(f.amountReserve and type(f.amountReserve.w) == "number", scale .. ": a reserved width")
        local s = ns.Player.Number(888888888)
        local w = ns.Render.TextWidth(f.measure, P.Settings()["amount.font"], f.boxes.amount.px, P.Settings()["amount.outline"],
            s .. " / " .. s)
        T.truthy(f.amountReserve.w >= w - 1e-6, scale .. ": at least the widest stand-in's width")
        local a, r = f.boxes.amount, f.railBox
        local l = a.x - f.amountReserve.w + (a.shift or 0)
        T.truthy(l + f.amountReserve.w + math.floor(ns.Style.IDENTITY_RAIL.name.pad * f.px.k / REF + 0.5) <= r.l + 1e-6, scale .. ": the reserved box clear of the rail")
        T.truthy((a.shift or 0) < 0, scale .. ": moved inward")
        T.eq(stub.secretArgErrors or 0, 0, scale .. ": no secret refused")
        T.eq(#stub.errors, 0, scale)
        ns.Workspace.Close()
    end
end)

-- == The narrow body and oversized text ==

T.test("rail profiles: on a narrow body the rail draws as set and runs past it", function()
    local ns, P, f = load()
    T.truthy(P.Set("w", 40))
    T.truthy(f.rail.frame:IsShown(), "the narrowest body still draws the rail")
    T.truthy(f.railBox.l < 0, "flipped at the right end, it runs past the left end")
    for _, w in ipairs({ 50, 60, 90, 140, 175 }) do
        T.truthy(P.Set("w", w))
        T.truthy(f.rail.frame:IsShown(), w .. ": drawn")
        T.truthy(f.px.head >= -f.railBox.t, w .. ": the head room holds it")
        T.near(f.head:GetWidth(), ns.Geometry.Px(f.frame, f.px.W), 1e-6, w .. ": the mover's cap spans the body")
        T.truthy(span(ns, P, f, "amount").l >= -1e-6, w .. ": the moved amount never leaves the body's left end")
    end
    T.truthy(P.Set("rail.flip", false))
    T.truthy(P.Set("w", 45))
    T.truthy(f.rail.frame:IsShown(), "unflipped too")
    T.truthy(f.railBox.r > f.px.W, "unflipped: past the right end")
    T.eq(#stub.errors, 0)
end)

T.test("rail profiles: oversized rail text and a 600 px widest draw as set, past the body", function()
    local ns, P, f = load({ unit = { name = "Pinnochiothelongestnameofallthetimes", health = 123456789,
        maxHealth = 123456789 } })
    T.truthy(P.Set("rail.name.size", 60))
    T.truthy(P.Set("rail.level.size", 60))
    T.truthy(P.Set("rail.maxWidth", 600))
    T.truthy(P.Set("amount.size", 40))
    T.truthy(P.Set("w", 120))
    T.truthy(f.rail.frame:IsShown(), "drawn")
    T.truthy(f.railBox.r - f.railBox.l > f.px.W, "wider than the body: " .. (f.railBox.r - f.railBox.l))
    T.truthy(P.Set("amount.align", "RIGHT"))
    T.truthy(f.rail.frame:IsShown(), "still drawn with the amount on its side")
    T.eq(#stub.errors, 0)
end)
