local stub = require("stub")
local W = require("target_world")
require("former_look").Use()

-- The portrait through the game's events and failures (docs/tasks/p3-portraits-review1.md
-- findings 2, 5, 6, 7, 8 and the lower items): a refused file, a settings change in a fight,
-- reaction and tap changes, the reset mark on a secret, the art's tint, the status group
-- going home with a hidden fallback, missing switches and a stopped part.

local REF = 1.2

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function sameColor(a, b, what)
    for i = 1, 3 do near(a[i], b[i], (what or "color") .. " [" .. i .. "]", 1e-4) end
end

local function load(o)
    o = o or {}
    local DUI, ns = W.load({ target = o.target == nil and W.ally() or o.target or nil, before = o.before })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    ns.mod.db.portraits.enabled = true
    ns.Portrait.Apply()
    return DUI, ns
end

local function partOf(inst)
    for _, p in ipairs(inst.Parts() or {}) do
        if p.Box then return p end
    end
end

T.test("portraits: a refused class file takes the fallback and never keeps the last unit's art", function()
    local _, ns = load({ target = W.ally({ class = "SHAMAN" }) })
    local h = partOf(ns.Player.Target).Box().housing
    local art = h.art
    T.eq(art:GetTexture(), ns.Media.PortraitIcon("CelInk", "SHAMAN", 32))
    local refused = ns.Media.PortraitIcon("CelInk", "PALADIN", 32)
    local real = art.SetTexture
    art.SetTexture = function(self, p, ...)
        if p == refused then return false end
        return real(self, p, ...)
    end
    W.retarget(W.ally({ class = "PALADIN" }))
    T.isnil(art:GetTexture(), "the Shaman's art is cleared")
    T.eq(art.__portraitUnit, "target", "the game's face, the chosen fallback")
    T.truthy(art:IsShown())
    ns.Daylight.SetOwn("portraits.fallback", "empty")
    T.isnil(art:GetTexture())
    T.falsy(art:IsShown(), "the empty housing")
    T.truthy(partOf(ns.Player.Target).Box():IsShown())
    ns.Daylight.SetOwn("portraits.fallback", "hide")
    T.falsy(partOf(ns.Player.Target).Box():IsShown(), "no portrait")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portraits: a texture call that raises is reported, never escapes, and clears the art", function()
    local _, ns = load({ target = W.ally({ class = "SHAMAN" }) })
    local part = partOf(ns.Player.Target)
    local art = part.Box().housing.art
    local broken = ns.Media.PortraitIcon("CelInk", "PALADIN", 32)
    local real = art.SetTexture
    art.SetTexture = function(self, p, ...)
        if p == broken then error("injected texture failure") end
        return real(self, p, ...)
    end
    local ok, err = pcall(W.retarget, W.ally({ class = "PALADIN" }))
    T.truthy(ok, "nothing escapes: " .. tostring(err))
    T.isnil(art:GetTexture(), "the Shaman's art is cleared")
    T.eq(art.__portraitUnit, "target", "the fallback draws")
    ok, err = pcall(part.Refresh)
    T.truthy(ok, "Refresh itself: " .. tostring(err))
    local reported = table.concat(stub.errors, "\n")
    T.truthy(reported:find("injected texture failure", 1, true), "reported to the error handler")
    stub.errors = {}
end)

T.test("portraits: a change in a fight waits; an event in it draws the old placement and look", function()
    local _, ns = load()
    local f = ns.Player.Production.Frame()
    local part = partOf(ns.Player.Production)
    local box, h = part.Box(), part.Box().housing
    local k = f.px.k / REF
    local old, new = math.floor(32 * k + 0.5), math.floor(55 * k + 0.5)
    stub.EnterCombat()
    ns.Daylight.SetOwn("portraits.playerSize", 55)
    ns.Daylight.SetOwn("portraits.housingAlpha", 0.4)
    stub.FireEvent("PORTRAITS_UPDATED")
    stub.FireEvent("UNIT_PORTRAIT_UPDATE", "player")
    near(box:GetWidth() * f.px.k, old, "placement waits", 1e-6)
    T.eq(h.lastW, old, "the drawing matches it")
    near(h.last.well.alpha, 0.85, "the look waits with it")
    stub.LeaveCombat()
    stub.RunTimers()
    near(box:GetWidth() * f.px.k, new, "placed after the fight", 1e-6)
    T.eq(h.lastW, new, "drawn at the same size")
    near(h.last.well.alpha, 0.4)
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portraits: the edge follows the target's reaction and tap as the body does", function()
    local _, ns = load({ target = W.mob() })
    local inst = ns.Player.Target
    local h = partOf(inst).Box().housing
    local hostile = ns.Style.M028.reactions.HOSTILE[1]
    sameColor(h.last.border.color, hostile, "hostile at first")
    stub.units.target.reaction = 5
    stub.FireEvent("UNIT_FACTION", "target")
    local friendly = inst.BodyPair(nil)()[1]
    T.truthy(math.abs(friendly[1] - hostile[1]) > 1e-3 or math.abs(friendly[2] - hostile[2]) > 1e-3, "the body changed")
    sameColor(h.last.border.color, friendly, "the edge follows UNIT_FACTION")
    stub.units.target.tapped = true
    stub.FireEvent("UNIT_FLAGS", "target")
    local tapped = inst.BodyPair(nil)()[1]
    sameColor(h.last.border.color, tapped, "the edge follows UNIT_FLAGS")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portraits: the reset mark never compares a secret; the art takes its tint", function()
    local _, ns = load()
    ns.Daylight.SetOwn("portraits.housingColor", { stub.Secret(0.2), 0.3, 0.4 })
    ns.Daylight.SetOwn("portraits.housingAlpha", stub.Secret(0.5))
    ns.Workspace.Open("portraits")
    local win = ns.Workspace.Window()
    local checked = 0
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            local o = c and c.o
            if o and o.reset then
                local ok, err = pcall(o.reset.isDefault)
                T.truthy(ok, (o.label or "?") .. ": " .. tostring(err))
                checked = checked + 1
            end
        end
    end
    T.truthy(checked > 5, "marks checked: " .. checked)
    T.truthy(pcall(ns.Workspace.Refresh), "the page refreshes")
    ns.Workspace.Close()
    ns.Daylight.SetOwn("portraits.housingColor", { 0.2, 0.3, 0.4 })
    ns.Daylight.SetOwn("portraits.housingAlpha", 0.85)

    local h = partOf(ns.Player.Production).Box().housing
    local r, g, b = h.art:GetVertexColor()
    sameColor({ r, g, b }, { 1, 1, 1 }, "white by default")
    ns.Daylight.SetOwn("portraits.playerTint", { 0.9, 0.5, 0.2 })
    r, g, b = h.art:GetVertexColor()
    sameColor({ r, g, b }, { 0.9, 0.5, 0.2 }, "the art's tint")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portraits: a portrait that does not show leaves the status group where it would be without one", function()
    local _, ns = load({ target = W.mob(), before = function() end })
    stub.units.target.pvp = true
    W.retarget(stub.units.target)
    local inst = ns.Player.Target
    local f = inst.Frame()
    local skull = f.status.icons.pvp
    T.truthy(skull:IsShown(), "the target's PvP flag")
    local function at() return { skull:GetPoint(1) } end
    ns.Daylight.SetOwn("portraits.target", false)
    local bare = at()
    T.eq(bare[2], f.frame, "at home on the frame")
    ns.Daylight.SetOwn("portraits.target", true)
    T.eq(at()[2], partOf(inst).Box(), "the face carries the flag")
    ns.Daylight.SetOwn("portraits.fallback", "hide")
    T.falsy(partOf(inst).Box():IsShown(), "no portrait")
    local back = at()
    T.eq(back[2], f.frame, "home again")
    near(back[4], bare[4], "the same x", 1e-6)
    near(back[5], bare[5], "the same y", 1e-6)
    ns.Daylight.SetOwn("portraits.fallback", "empty")
    T.eq(at()[2], partOf(inst).Box(), "the empty housing carries it")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portraits: a missing switch reads its default, never off", function()
    local _, ns = load()
    ns.mod.db.portraits.mirror = nil
    ns.mod.db.portraits.target = nil
    T.eq(ns.Portrait.Get("mirror"), true)
    T.eq(ns.Portrait.Get("target"), true)
    ns.mod.db.portraits.mirror = "yes"
    T.eq(ns.Portrait.Get("mirror"), true, "a value of the wrong kind")
end)

T.test("portraits: a stopped portrait stays down through every later change", function()
    local _, ns = load({ target = W.mob() })
    local part = partOf(ns.Player.Target)
    local art = part.Box().housing.art
    T.eq(art.__portraitUnit, "target")
    ns.mod.db.target.enabled = false
    ns.Player.Target.Apply()
    T.falsy(part.Box():IsShown(), "stopped with its frame")
    local faces = 0
    local real = _G.SetPortraitTexture
    _G.SetPortraitTexture = function(...)
        faces = faces + 1
        return real(...)
    end
    ns.Daylight.SetOwn("portraits.playerAlpha", 0.5)
    stub.FireEvent("PORTRAITS_UPDATED")
    _G.SetPortraitTexture = real
    T.eq(faces, 0, "no face drawn for the stopped target")
    T.falsy(art:IsShown(), "its art stays hidden")
    T.falsy(part.Box():IsShown())
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portraits: a fixture's class is its own; the live class is never read", function()
    local _, ns = load()
    local I = {
        IsPlayer = function() error("read the live unit") end,
        ClassToken = function() error("read the live class") end,
    }
    T.eq(ns.Portrait.Token(I, { portraitClass = "SHAMAN" }), "SHAMAN")
    T.isnil(ns.Portrait.Token(I, {}), "a fixture with no class")
    T.isnil(ns.Portrait.Token(I, { portraitClass = stub.Secret("MAGE") }), "never a secret")
end)
