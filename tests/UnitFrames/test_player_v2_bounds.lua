local stub = require("stub")
require("former_look").Use()

-- D8's class label, visual boundaries and text shadows on the V2 Player
-- (docs/tasks/v2-text-rulings.yaml): the label after the name, the mover over the whole
-- assembly with the housing kept in place, the click area kept to the housing.

local function player(o)
    o = o or {}
    return { name = o.name or "Pinno", class = o.class or "SHAMAN", isPlayer = true, health = 3900, maxHealth = 3900,
        pct = 100, mana = 500, maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player(o.unit) })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()

    -- The floating name and the class label draw only with the identity rail off (Option A).

    if o.rail == false then ns.Player.Set("rail.on", false) end
    return DUI, ns
end

local function near3(a, b)
    for i = 1, 3 do if math.abs(a[i] - b[i]) > 1e-6 then return false end end
    return true
end

local function q(f, r) return math.floor(r * f.px.k / 1.2 + 0.5) end

-- == The class label ==

T.test("v2 bounds: the class label is off by default and sits after the name when on", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    T.falsy(f.text.classLabel:IsShown(), "off by curated default")
    T.eq(P.Settings().showClassLabel, false)
    T.truthy(P.Set("showClassLabel", true))
    local fs = f.text.classLabel
    T.falsy(fs:IsShown(), "the identity rail on: not drawn")
    T.eq(rawget(ns.Layout.Peek("player"), "showClassLabel"), true, "the stored value kept")
    T.truthy(P.Set("rail.on", false))
    T.truthy(fs:IsShown(), "the rail off: shown")
    T.eq(stub.Text(fs), "SHAMAN", "the class in capitals")
    local nb, b = f.boxes.name, f.boxes.classLabel
    T.near(b.x, nb.x + q(f, 50), 1e-6, "a short name: 50 px after the name's start (027)")
    local nameBase = nb.top + ns.Style.UNIT.ascent * nb.px
    T.near(b.top + ns.Style.UNIT.ascent * b.px, nameBase + q(f, -1), 1e-6, "its baseline 1 px over the name's")
    T.near(select(2, fs:GetFont()), ns.Geometry.Px(fs, 10.5 * f.px.k / 1.2), 1e-6, "10.5 reference px")
    T.truthy(near3({ fs:GetTextColor() }, ns.Style.R1.highlight.SHAMAN), "Shaman's 027 highlight")
    T.truthy(P.Set("classLabel.source", "custom"))
    T.truthy(P.Set("classLabel.custom", { 1, 0, 0 }))
    T.truthy(near3({ fs:GetTextColor() }, { 1, 0, 0 }), "the player's color wins")
    P.Reset("classLabel.source")
    T.truthy(near3({ fs:GetTextColor() }, ns.Style.R1.highlight.SHAMAN), "reset: the highlight again")
    T.truthy(P.Set("classLabel.x", 4))
    T.near(f.boxes.classLabel.x, nb.x + q(f, 50) + math.floor(4 * f.px.k + 0.5), 1e-6, "its own X")
    T.eq(#stub.errors, 0)
end)

T.test("v2 bounds: after a long name the label keeps its gap, and it hides before running into the amount", function()
    local _, ns = load({ unit = { name = "Pinnochio" } })
    local P, f = ns.Player, ns.Player.Frame()

    -- The floating name and the amount at the end: the arrangement without the identity rail.

    T.truthy(P.Set("rail.on", false))
    T.truthy(P.Set("amount.align", "RIGHT"))
    T.truthy(P.Set("amount.y", 38 / 1.2), "the amount up on the name's line")

    -- The client reads a formatted text back as its string; the fake game keeps the format.

    f.text.amount.GetText = function(self) return stub.Text(self) end
    stub.FireEvent("UNIT_HEALTH", "player")
    T.truthy(P.Set("showClassLabel", true))
    local nb, b = f.boxes.name, f.boxes.classLabel
    f.measure:SetText(stub.Text(f.text.name))
    local nw = f.measure:GetStringWidth() / ns.Geometry.Px(f.text.name, 1)
    T.truthy(nw > q(f, 50), "the name is wider than 50 px")
    T.near(b.x, nb.x + nw + q(f, 8), 1e-6, "8 px after the name's measured end")
    T.truthy(f.text.classLabel:IsShown(), "clear of the amount")
    T.truthy(P.Set("nameLimitLen", 0))
    stub.units.player.name = "Pinnochiothelongestnamethereeverwasandmore"
    stub.FireEvent("UNIT_NAME_UPDATE", "player")
    T.falsy(f.text.classLabel:IsShown(), "it would run into the amount: hidden")
    stub.units.player.name = "Pinno"
    stub.FireEvent("UNIT_NAME_UPDATE", "player")
    T.truthy(f.text.classLabel:IsShown(), "room again: shown")
end)

-- == The mover and the click area ==

-- The button is the housing assembly, as before D8: its size, hit rect and housing place do not
-- follow the texts above it.
T.test("v2 bounds: the button stays the housing; clicks stay on it; the texts above sit in the head room", function()
    local _, ns = load({ rail = false })
    local P, f = ns.Player, ns.Player.Frame()
    T.truthy(P.Set("showName", true), "the floating name on, as a profile that turned it on")
    local g, frame = f.px, f.frame
    local H = frame:GetHeight()
    T.near(H, ns.Geometry.Px(frame, g.frameH), 1e-6, "the body's height only")
    local hit = frame.__hitRect
    T.eq(hit[1] .. "," .. hit[2] .. "," .. hit[3], "0,0,0", "the housing's top, sides as before")
    T.near(hit[4], ns.Geometry.Px(frame, g.frameH - g.total), 1e-6, "below, as before")
    local _, _, _, _, hy = f.health:GetPoint(1)
    T.near(hy, 0, 1e-6, "the housing at the button's top")
    T.truthy(g.head > 0, "room above the housing")
    T.truthy(f.boxes.name.top >= -g.head and f.boxes.name.top < 0, "the name above the housing, inside the room")
    T.truthy(f.boxes.amount.top >= 0 and f.boxes.amount.top + f.boxes.amount.px <= g.H, "the amount on the bar")
    local p, rel, rp = f.head:GetPoint(1)
    T.eq(p .. " " .. rp, "BOTTOMLEFT TOPLEFT", "the head area sits on the button's top")
    T.eq(rel, frame)
    T.near(f.head:GetHeight(), ns.Geometry.Px(frame, g.head), 1e-6, "as tall as the room")
    T.falsy(f.head:IsMouseEnabled(), "and takes no clicks")
    T.truthy(P.Set("showClassLabel", true))
    T.truthy(P.Set("name.size", 30))
    T.near(frame:GetHeight(), H, 1e-6, "a larger name: the button keeps its height")
    T.truthy(f.boxes.classLabel.top >= -f.px.head, "the class label inside the room too")
    P.Reset("name.size")
    P.Reset("showClassLabel")
    T.truthy(P.Set("architecture", "porcelain"))
    T.eq(f.px.head, 0, "Porcelain's texts are inside the body: no room")
    T.eq(#stub.errors, 0)
end)

-- Unlock mode: Daylight UI's handle covers the button; a cap on it covers the head room.
T.test("v2 bounds: in unlock mode the mover's box covers the texts above the housing; a drag on it is the handle's", function()
    local DUI, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    local key = ns.Layout.MoverKey(ns.Player.KEY)
    SlashCmdList.PENULTIMATEUI("unlock")
    local h = DUI.Movers.Handle(key)
    T.truthy(h and h:IsShown(), "the handle is up")
    local cap
    for _, child in ipairs({ h:GetChildren() }) do
        if select(2, child:GetPoint(1)) == f.head then cap = child end
    end
    T.truthy(cap and cap:IsShown(), "a cap on it, over the head room")
    T.truthy(cap:IsMouseEnabled(), "it takes the mouse")
    local seen
    local was = h:GetScript("OnDragStart")
    h:SetScript("OnDragStart", function(self) seen = self end)
    cap:GetScript("OnDragStart")(cap)
    T.eq(seen, h, "a drag on the cap runs the handle's own")
    h:SetScript("OnDragStart", was)
    DUI.Movers.Lock()
    T.falsy(cap:IsVisible(), "locked: gone with the handle")
    T.truthy(P.Set("architecture", "porcelain"))
    SlashCmdList.PENULTIMATEUI("unlock")
    T.falsy(cap:IsShown(), "no room: no cap")
    T.truthy(P.Set("architecture", "v2"))
    T.truthy(cap:IsShown(), "room again: the cap again")
    DUI.Movers.Lock()
    T.eq(#stub.errors, 0)
end)

-- The cap on the player's handle, found among the handle's children by its anchor on f.head.
local function capOf(h, f)
    for _, child in ipairs({ h:GetChildren() }) do
        if select(2, child:GetPoint(1)) == f.head then return child end
    end
end

-- Round 2, E: Daylight UI makes and shows a handle only in Movers.Recheck. Every path to it after
-- unlocking caps the handle: an unlock area ticked on in the unlock box, a piece back in use.
T.test("v2 bounds: a handle made or shown after unlocking gets its cap", function()
    local DUI, ns = load()
    local f = ns.Player.Frame()
    local M = DUI.Movers
    local key = ns.Layout.MoverKey(ns.Player.KEY)
    local area = M.AreaOf(key)
    M.SetAreaShown(area, false)
    SlashCmdList.PENULTIMATEUI("unlock")
    T.falsy(M.Handle(key) and M.Handle(key):IsShown(), "its area hidden: no handle")
    M.SetAreaShown(area, true)
    local h = M.Handle(key)
    T.truthy(h and h:IsShown(), "the area ticked on: the handle")
    local cap = capOf(h, f)
    T.truthy(cap and cap:IsShown(), "and its cap, with no layout between")
    T.truthy(cap:IsMouseEnabled())
    M.Lock()
    T.eq(#stub.errors, 0)

    -- A piece out of use when unlocked has no handle; back in use, its handle is made, capped.

    DUI, ns = load()
    f, M = ns.Player.Frame(), DUI.Movers
    ns.Layout.Active(ns.Player.KEY, false)
    SlashCmdList.PENULTIMATEUI("unlock")
    T.eq(M.Handle(key), nil, "out of use: no handle yet")
    ns.Layout.Active(ns.Player.KEY, true)
    h = M.Handle(key)
    T.truthy(h and h:IsShown(), "back in use: the handle")
    cap = capOf(h, f)
    T.truthy(cap and cap:IsShown() and cap:IsMouseEnabled(), "and its cap")
    M.Lock()
    T.eq(#stub.errors, 0)
end)

-- Round 2, H: the cap lets go of the mouse the moment the mover locks, not after the fade.
T.test("v2 bounds: the cap takes no mouse once locked, during the handle's fade", function()
    local DUI, ns = load()
    local f = ns.Player.Frame()
    local M = DUI.Movers
    local key = ns.Layout.MoverKey(ns.Player.KEY)
    SlashCmdList.PENULTIMATEUI("unlock")
    local cap = capOf(M.Handle(key), f)
    T.truthy(cap:IsMouseEnabled(), "unlocked: it takes the mouse")
    M.Lock()
    T.falsy(cap:IsMouseEnabled(), "locked: at once")
    SlashCmdList.PENULTIMATEUI("unlock")
    T.truthy(cap:IsMouseEnabled(), "unlocked again")
    M.Lock()
    T.eq(#stub.errors, 0)
end)

-- Findings 4, 6 and 7 of round 1: nothing rewrites the saved spot, at any scale, for any change
-- of the texts.
T.test("v2 bounds: the saved spot is never moved by the texts, at mover scale 2 too", function()
    local DUI, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    local key = ns.Layout.MoverKey(ns.Player.KEY)
    local positions = DUI.DB.Positions()
    local spot = { 10, 100 }
    positions[key] = spot
    ns.Daylight.Mover.SetPieceScale(key, 2)
    P.Layout()
    T.near(ns.Layout.Scale(f.frame), 2, 1e-9, "the frame at 200%")
    local function check(what)
        T.eq(positions[key], spot, what .. ": the same saved spot")
        T.eq(spot[1] .. "," .. spot[2] .. "," .. tostring(spot.at), "10,100,nil", what .. ": unchanged")
        local _, _, _, x, y = f.frame:GetPoint(1)
        T.near(x * 2, 10, 1e-6, what .. ": the button's center on it")
        T.near(y * 2, 100, 1e-6, what)
    end
    check("laid out")
    T.truthy(P.Set("name.size", 30))
    check("a larger name")
    T.truthy(P.Set("name.y", 12))
    check("the name raised")
    T.truthy(P.Set("showClassLabel", true))
    check("the class label on")
    P.Reset("name.size")
    P.Reset("name.y")
    check("reset")
    T.eq(rawget(ns.Layout.Peek("player"), "moverRoom"), nil, "no room is stored")
    T.eq(#stub.errors, 0)
end)

-- Finding 5: the grip measures the button, which is the housing assembly.
T.test("v2 bounds: a grip release after a width-only resize keeps the health height", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    local s = ns.Layout.Peek("player")
    local h = P.Settings().h
    T.truthy(P.Set("name.y", 10))
    f.grip:GetScript("OnMouseUp")(f.grip)
    T.near(P.Settings().h, h, 1e-6, "the health height as it was")
    f.grip:GetScript("OnMouseUp")(f.grip)
    T.near(s.h or h, h, 1e-6, "and again: no growth")
end)

-- Finding 12: the aura rows below hang off the button's bottom, which the texts never move.
T.test("v2 bounds: aura rows below the frame keep their place when a text moves up", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    T.truthy(P.Set("auras.buffSpot", "below"))
    stub.RunTimers()                               -- the class resources take their room below the frame on the next tick
    local c = ns.PlayerAuras.Set().buff
    T.truthy(c, "the buff row is made")
    local function where()
        local p, rel, rp, x, y = c:GetPoint(1)
        return table.concat({ p, tostring(rel == f.frame), rp, stub.Plain(x), stub.Plain(y) }, ",")
    end
    local H, before = f.frame:GetHeight(), where()
    T.truthy(P.Set("name.y", 20))
    T.near(f.frame:GetHeight(), H, 1e-6, "the button's height kept")
    T.eq(where(), before, "the row's anchor kept")
end)

-- Round 2, F: with the name and amount above the housing (027), the rows set above the frame sit
-- above the room those texts take (Player.HeadRoom), so no aura button lies over them. A change
-- of that room places the rows again, after a fight when it comes in one. With no texts above
-- the housing (Porcelain) the rows sit on the frame as before.
T.test("v2 bounds: aura rows above the frame sit above the name, amount and class label", function()
    local _, ns = load({ rail = false })
    local P, f = ns.Player, ns.Player.Frame()
    local PA, G = ns.PlayerAuras, ns.Style.AURA.gap
    T.truthy(P.Set("showClassLabel", true))
    local function check(what, room)
        local set = PA.Set()
        local head = ns.Geometry.Px(f.frame, f.px.head)
        if room then T.truthy(head > 0, what .. ": room above the housing") else T.eq(f.px.head, 0, what .. ": no room") end
        local boxes = PA.Boxes(set.plan)
        for _, kind in ipairs({ "buff", "debuff" }) do
            local b, c = boxes[kind], set[kind]
            T.truthy(b, what .. ": the " .. kind .. " row")
            T.truthy(b.y + b.h <= -(head + G) + 1e-6, what .. ": the " .. kind .. " row above the room")
            local p, rel, rp, _, y = c:GetPoint(1)
            if kind == "buff" and not set.plan.paired then
                T.eq(p .. " " .. rp, "BOTTOMLEFT TOPLEFT", what .. ": the buffs over the debuffs")
                T.eq(rel, set.debuff)
                p, rel, rp, _, y = set.debuff:GetPoint(1)
            end
            T.eq(p:sub(1, 6) .. " " .. rp, "BOTTOM TOPLEFT", what .. ": grows up from the frame's top")
            T.eq(rel, f.frame)
            T.truthy(stub.Plain(y) >= head + G - 1e-6, what .. ": the " .. kind .. " container's bottom over the room")
        end
    end
    check("the defaults (stacked)", true)
    T.falsy(PA.Set().plan.paired, "stacked at the defaults")
    P.Set("auras.debuffSize", 24)
    P.Set("auras.debuffPerRow", 4)
    P.Set("auras.debuffGrow", "left")
    T.truthy(PA.Set().plan.paired)
    check("paired", true)
    local head = f.px.head
    T.truthy(P.Set("name.y", 14))
    T.truthy(f.px.head > head, "the name raised: more room")
    check("the name raised", true)
    stub.EnterCombat()
    T.truthy(P.Set("name.y", 24))
    stub.LeaveCombat()
    check("raised in a fight, placed after it", true)
    P.Reset("name.y")
    T.truthy(P.Set("architecture", "porcelain"))
    check("Porcelain", false)
    T.eq(#stub.errors, 0)
end)

-- Round 2, A to C: a store laid out under 812a8ed holds moverRoom. The first-use rule's step 3
-- drops the key and writes no position, whatever the saved spot or the positions table holds.
T.test("v2 bounds: a stored moverRoom is dropped and no saved spot moves", function()
    local DUI, ns = load()
    local P = ns.Player
    local key = ns.Layout.MoverKey(P.KEY)
    local positions = DUI.DB.Positions()
    local st = ns.Layout.Peek("player")
    local function check(spot, what)
        st.sizeRule = 2
        st.moverRoom = 20
        positions[key] = spot
        local was = table.concat({ spot[1], spot[2], tostring(spot.at), tostring(spot.ax), tostring(spot.ay) }, ",")
        P.Layout()
        T.eq(rawget(st, "moverRoom"), nil, what .. ": the key is gone")
        T.eq(rawget(st, "sizeRule"), P.SIZE_RULE, what .. ": marked")
        T.eq(positions[key], spot, what)
        T.eq(table.concat({ spot[1], spot[2], tostring(spot.at), tostring(spot.ax), tostring(spot.ay) }, ","), was,
            what .. ": the saved spot as it was")
    end
    check({ 10, 100 }, "center")
    check({ 10, 100, at = "TOPLEFT", ax = -50, ay = 120 }, "top left")
    ns.Daylight.Mover.SetPieceScale(key, 2)
    check({ 10, 100 }, "at 200%")
    T.eq(ns.Daylight.Mover.Grow, nil, "nothing left that writes a spot")
    T.eq(#stub.errors, 0)
end)

-- Step 3 alone runs on a store at step 2: the values first use moved stay the player's.
T.test("v2 bounds: the moverRoom step leaves a step-2 store's own values", function()
    local _, ns = load()
    local P = ns.Player
    local st = ns.Layout.Peek("player")
    local k = P.FirstUseKeys()[1]
    local v = P.Settings()[k]
    v = type(v) == "number" and v + 1 or v
    rawset(st, k, v)
    st.sizeRule = 2
    st.moverRoom = 3
    P.Layout()
    T.eq(rawget(st, k), v, k .. " kept")
    T.eq(rawget(st, "moverRoom"), nil)
end)

-- Round 2, I: the store is filled once, and again when a key is added after that fill or the
-- store loses its schema mark (wiped in place), so no key reads nil.
T.test("v2 bounds: a key added after the store's first fill, and a store wiped in place, read their defaults", function()
    local _, ns = load()
    local P = ns.Player
    T.eq(P.Settings().zzRoundTwo, nil, "filled, no such key yet")
    P.Prop("content", "test", "zzRoundTwo", 7, { lo = 0, hi = 10 })
    T.eq(P.Settings().zzRoundTwo, 7, "a followed key added later reads its default")
    T.eq(ns.Player.Frame() and P.Settings().zzRoundTwo, 7)
    P.DEFAULTS.zzFilledLater = { 1 }
    T.eq(type(rawget(ns.Layout.Peek("player"), "zzFilledLater")), "nil", "not stored until the next read")
    T.eq(type(P.Settings().zzFilledLater), "table", "a filled key added later is filled")
    local raw = ns.Layout.Peek("player")
    for k in pairs(raw) do raw[k] = nil end
    T.eq(type(P.Settings().home), "table", "wiped in place: filled again")
    T.eq(P.Settings().zzRoundTwo, 7)
    T.eq(#stub.errors, 0)
end)

-- == Text shadows ==

T.test("v2 bounds: each health text has its own shadow switch, with reset to the body's default", function()
    stub.pluginLoaded = nil         -- the former look stores the switches
    local _, ns = load({ rail = false })
    require("former_look").Use()
    local P, f = ns.Player, ns.Player.Frame()
    T.truthy(P.Set("showClassLabel", true))
    local want = { name = false, amount = false, percent = false, classLabel = false }
    for name, on in pairs(want) do
        local fs = f.text[name]
        T.eq(P.Settings()[name .. ".shadow"], on, name .. ": the body's default")
        T.truthy(P.Set(name .. ".shadow", not on))
        local function shadow() return (fs.__shadowOffset or { 0 })[1] ~= 0 end
        T.eq(shadow(), not on, name .. ": switched")
        P.Reset(name .. ".shadow")
        T.eq(shadow(), on, name .. ": reset")
    end
end)

-- == Round 1's text findings ==

-- Finding 3: a text placed in a fight waits for the fight's end, and then is placed.
T.test("v2 bounds: a text change in a fight is placed when the fight ends", function()
    local _, ns = load({ rail = false })
    local P, f = ns.Player, ns.Player.Frame()
    local top, head = f.boxes.name.top, f.px.head
    stub.EnterCombat()
    T.truthy(P.Set("name.y", 10))
    T.truthy(P.Set("showClassLabel", true))
    T.eq(f.boxes.name.top, top, "in the fight the name stays")
    T.eq(select(2, P.Pending()), true, "its layout waits")
    stub.LeaveCombat()
    T.near(f.boxes.name.top, top - math.floor(10 * f.px.k + 0.5), 1e-6, "the fight over: raised")
    T.truthy(f.px.head > head, "the head room with it")
    T.truthy(f.text.classLabel:IsShown(), "and the class label shown")
    T.eq(#stub.errors, 0)
end)

-- Finding 11: the class label is placed after the name; it has no alignment of its own to offer.
T.test("v2 bounds: the class label offers no alignment control it would ignore", function()
    local _, ns = load({ rail = false })
    T.eq(ns.Player.SETTINGS["classLabel.align"], nil, "no such setting")
    T.truthy(ns.Player.SETTINGS["name.align"], "the other texts keep theirs")
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(4)
    ns.WorkspacePlayer.SelectText("classLabel")
    ns.Workspace.Refresh()
    win = ns.Workspace.Window()
    local align
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if type(c) == "table" and c.o and c.o.label == "Alignment" then align = c end
        end
    end
    T.truthy(align, "the Alignment control is on the page")
    T.truthy(align.o.disabled(), "and off for the class label")
    ns.WorkspacePlayer.SelectText("name")
    T.falsy(align.o.disabled(), "on for the name")
    ns.Workspace.Close()
end)
