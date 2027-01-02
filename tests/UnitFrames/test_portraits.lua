local stub = require("stub")
local W = require("target_world")
require("former_look").Use()

-- Class portraits (Study 058-C-R2; docs/tasks/p3-portraits.yaml): a square of class art in a
-- beveled housing beside the Player and the Target, shipped off with its own switch; the owner's
-- selection as the defaults; the fallbacks; the mirrored bevel with the art unflipped; every
-- layer's controls. The status icons on the portrait are in test_portraits_icons.lua.

local REF = 1.2

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function sameColor(a, b, what)
    for i = 1, 3 do near(a[i], b[i], (what or "color") .. " [" .. i .. "]", 1e-4) end
end

-- The world with the Player and the Target on, and the portraits on unless o.portraits is false.
local function load(o)
    o = o or {}
    local DUI, ns = W.load({ target = o.target == nil and W.ally() or o.target or nil, before = o.before })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    if o.portraits ~= false then
        ns.mod.db.portraits.enabled = true
        ns.Portrait.Apply()
    end
    return DUI, ns
end

local function partOf(inst)
    for _, p in ipairs(inst.Parts() or {}) do
        if p.Box then return p end
    end
end

local function boxOf(inst)
    local p = partOf(inst)
    return p and p.Box()
end

T.test("portraits: ship off; the switch is PenUltimate UI's own and nothing is drawn while it is off", function()
    local _, ns = load({ portraits = false })
    T.eq(ns.mod.db.portraits.enabled, false, "the module's default")
    local box = boxOf(ns.Player.Production)
    T.truthy(box, "the part is made with the frame")
    T.falsy(box:IsShown(), "hidden while off")
    T.falsy(boxOf(ns.Player.Target):IsShown())
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portraits: the comic badge is the default, on for the party and off for the Player and the Target", function()
    stub.pluginLoaded = nil                     -- the shipped look, not the former one
    local _, ns = load({ portraits = false })
    require("former_look").Use()
    local d, PO = ns.DEFAULTS.portraits, ns.Style.PORTRAIT
    T.eq(d.collection, PO.collection)
    T.eq(ns.Media.PORTRAIT_COLLECTIONS[1], PO.collection, "the first of the list")
    T.eq(d.shape, "round")
    T.eq(d.edgeSource, "ink", "black ink")
    T.eq(d.mirror, true, "the target's bevel mirrored")
    T.eq(d.playerSize, PO.size)
    T.eq(d.targetSize, PO.size)
    T.eq(d.playerGap, PO.tagGap)
    T.eq(d.targetGap, PO.tagGap)
    T.eq(d.playerAlpha, 1, "artwork 100%")
    near(d.housingAlpha, 0.85, "housing 85%")
    T.eq(d.edgeAlpha, 1, "edge 100%")
    T.eq(d.edgeSize, PO.edge.size, "the ink stroke")
    T.eq(d.playerSide, "right", "inner: right of the player")
    T.eq(d.targetSide, "left", "inner: left of the target")
    T.eq(d.partySide, "left")
    T.eq(d.partySize, PO.party.size)
    T.eq(d.partyGap, PO.party.gap)
    T.eq(d.partyAlpha, 1)
    T.eq(d.enabled and d.party, true, "the party's badges shown")
    T.falsy(d.player or d.target, "the eyes stand on the Player and the Target instead")
end)

T.test("portraits: every collection's nine class files are registered and on disk", function()
    local _, ns = load({ portraits = false })
    local M, n = ns.Media, 0
    T.eq(#M.PORTRAIT_COLLECTIONS, 6)
    T.eq(#M.PORTRAIT_CLASSES, 9)
    for _, c in ipairs(M.PORTRAIT_COLLECTIONS) do
        for _, token in ipairs(M.PORTRAIT_CLASSES) do
            local path = M.Portrait(c, token)
            T.truthy(path, c .. " " .. token)
            local rel = path:gsub("^Interface\\AddOns\\", ""):gsub("\\", "/")
            local fh = io.open(rel, "rb") or io.open("../" .. rel, "rb")
            T.truthy(fh, "on disk: " .. rel)
            if fh then
                local head = fh:read(18)
                fh:close()
                T.eq(head:byte(3), 2, rel .. ": uncompressed true color")
                T.eq(head:byte(13) + 256 * head:byte(14), 256, rel .. ": 256 wide")
                T.eq(head:byte(15) + 256 * head:byte(16), 256, rel .. ": 256 high")
                T.eq(head:byte(17), 32, rel .. ": 32 bits")
                n = n + 1
            end
        end
    end
    T.eq(n, 54)
    T.isnil(M.Portrait("CelInk", "DEATHKNIGHT"), "a class the collection lacks")
    T.isnil(M.Portrait("Nope", "MAGE"), "a collection that does not exist")
    T.isnil(M.Portrait("CelInk", stub.Secret("MAGE")), "a secret token is never a key")
end)

T.test("portraits: the player's class art right of the body, 32 px, centered on its top line", function()
    local _, ns = load()
    local inst = ns.Player.Production
    local f = inst.Frame()
    local box = boxOf(inst)
    T.truthy(box:IsShown(), "shown")
    local h = box.housing
    T.eq(h.art:GetTexture(), ns.Media.PortraitIcon("CelInk", "MAGE", 32), "the Mage's Cel Ink art")
    T.truthy(h.art:IsShown())
    local k = f.px.k / REF
    near(box:GetWidth() * f.px.k, math.floor(32 * k + 0.5), "32 reference px", 1e-6)
    near(box:GetHeight() * f.px.k, math.floor(32 * k + 0.5), "square", 1e-6)
    local p1, rel, p2, x, y = box:GetPoint(1)
    T.eq(p1, "TOPLEFT")
    T.eq(rel, f.health, "beside the body")
    T.eq(p2, "TOPRIGHT")
    near(x * f.px.k, math.floor(ns.Style.PORTRAIT.tagGap * k + 0.5), "clear of the name tag", 1e-6)
    near(y * f.px.k, math.floor(math.floor(32 * k + 0.5) / 2 + 0.5), "its middle on the body's top line", 1e-6)
    T.isnil(box:IsMouseEnabled() or nil, "takes no mouse")
    T.eq(h.last.side, "left", "not mirrored on the right")
    T.eq(h.last.tail.cut, h.last.cut, "two opposite corners cut alike")
    T.eq(h.last.tail.lean, "bottom")
    T.eq(h.last.cut, 5, "a bevel of min(5, size / 4)")
    near(h.last.well.alpha, 0.85, "housing 85%")
    sameColor(h.last.well.color, ns.Style.Hex("1a2022"), "graphite well")
    T.eq(h.last.border.size, 1.5)
    T.eq(h.last.border.alpha, 1)
    sameColor(h.last.border.color, ns.Style.M028.classes.MAGE[1], "the Mage's class pigment")
    T.eq(h.art:GetAlpha(), 1, "artwork 100%")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portraits: the target's portrait left of its body, its bevel mirrored and its art unflipped", function()
    local _, ns = load({ target = W.ally({ class = "SHAMAN" }) })
    local inst = ns.Player.Target
    local f = inst.Frame()
    local box = boxOf(inst)
    T.truthy(box:IsShown())
    local h = box.housing
    T.eq(h.art:GetTexture(), ns.Media.PortraitIcon("CelInk", "SHAMAN", 32))
    local p1, rel, p2 = box:GetPoint(1)
    T.eq(p1, "TOPRIGHT")
    T.eq(rel, f.health)
    T.eq(p2, "TOPLEFT")
    T.eq(h.last.side, "right", "the bevel mirrored: the top right and bottom left cut")
    T.truthy(h.mirror)
    local c = h.art.__texCoord
    T.eq(table.concat(c, ","), "0,1,0,1", "the whole art, never flipped")
    -- The mask over each cut corner: the angle on the right, the tail on the left.
    T.truthy(h.chassis and h.tails and h.tails[1], "the angle and the tail masks")
    T.eq(select(1, h.chassis:GetPoint(1)), "TOPRIGHT", "the angle at the top right")
    T.eq(select(1, h.tails[1]:GetPoint(1)), "BOTTOMLEFT", "the tail on the bottom left corner")
    local worn = 0
    for i = 1, h.art:GetNumMaskTextures() do
        local m = h.art:GetMaskTexture(i)
        if m == h.chassis or m == h.tails[1] then worn = worn + 1 end
    end
    T.eq(worn, 2, "the art wears both masks")
    sameColor(h.last.border.color, ns.Style.M028.classes.SHAMAN[1], "the Shaman's pigment")
    ns.mod.db.portraits.mirror = false
    ns.Portrait.Apply()
    T.eq(h.last.side, "left", "mirroring off")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portraits: an NPC falls back to the game's square face, never class art; a fixture never reads it", function()
    local _, ns = load({ target = W.mob() })
    local box = boxOf(ns.Player.Target)
    local h = box.housing
    T.truthy(box:IsShown(), "shown")
    T.isnil(h.art:GetTexture(), "no class art for a creature")
    T.eq(h.art.__portraitUnit, "target", "the game's face")
    T.eq(h.art.__portraitSquare, true, "square: the housing masks it")
    sameColor(h.last.border.color, ns.Style.M028.reactions.HOSTILE[1], "a hostile mob's reaction pigment")
    ns.mod.db.portraits.fallback = "empty"
    ns.Portrait.Apply()
    T.falsy(h.art:IsShown(), "the empty housing")
    T.truthy(box:IsShown())
    T.truthy(h.well:IsShown(), "its well")
    ns.mod.db.portraits.fallback = "hide"
    ns.Portrait.Apply()
    T.falsy(box:IsShown(), "no portrait")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portraits: an unknown class, a hidden class and a missing collection fall back safely", function()
    local _, ns = load({ target = W.ally({ class = "DEATHKNIGHT" }) })
    local box = boxOf(ns.Player.Target)
    local h = box.housing
    T.isnil(h.art:GetTexture(), "no file named for a class the collection lacks")
    T.eq(h.art.__portraitUnit, "target", "the game's face instead")
    W.retarget(W.ally({ class = "PRIEST" }))
    T.eq(h.art:GetTexture(), ns.Media.PortraitIcon("CelInk", "PRIEST", 32), "a new target's class")
    -- A class the client hides (a secret token) is never a key or a compared value.
    local u = stub.units.target
    u.class = stub.Secret("PRIEST")
    W.retarget(u)
    T.isnil(h.art:GetTexture(), "no art from a secret class")
    T.truthy(box:IsShown(), "the fallback shows")
    -- A saved collection that no longer exists reads as the default.
    ns.mod.db.portraits.collection = "Gone"
    W.retarget(W.ally({ class = "PRIEST" }))
    T.eq(h.art:GetTexture(), ns.Media.PortraitIcon("CelInk", "PRIEST", 32), "the default collection")
    ns.mod.db.portraits.collection = "HeavyInk"
    ns.Portrait.Apply()
    T.eq(h.art:GetTexture(), ns.Media.PortraitIcon("HeavyInk", "PRIEST", 32), "each collection selectable")
    W.retarget(nil)
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portraits: each layer's controls on the page change the drawing and reset", function()
    local _, ns = load({ target = W.ally() })
    local labels, swept = {}, 0
    ns.Workspace.Open("portraits")
    local win = ns.Workspace.Window()
    labels["PenUltimate UI portraits"] = "header"
    for _, b in ipairs(T.sections(win)) do
        b:GetScript("OnClick")(b)
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                local o = c and c.o
                if o and o.label then
                    labels[o.label] = b.text:GetText()
                    if o.get and o.set and o.reset and o.label ~= "PenUltimate UI portraits" and o.label ~= "Portrait"
                        and not (type(o.disabled) == "function" and o.disabled()) then
                        T.truthy(o.reset.isDefault(), "at its default: " .. o.label)
                        local v = o.get()
                        if type(v) == "boolean" then o.set(not v)
                        elseif type(v) == "table" then o.set({ 0.1, 0.2, 0.35 })
                        elseif type(v) == "number" then o.set(math.abs(v - o.min) > 1e-6 and o.min or o.max)
                        else
                            local pick
                            for _, ch in ipairs(o.choices()) do if ch[1] ~= v then pick = pick or ch[1] end end
                            o.set(pick)
                        end
                        T.falsy(o.reset.isDefault(), "changed: " .. o.label)
                        o.reset.run()
                        T.truthy(o.reset.isDefault(), "reset: " .. o.label)
                        swept = swept + 1
                    end
                end
            end
        end
    end
    ns.Workspace.Close()
    for _, label in ipairs({ "PenUltimate UI portraits", "Art style", "Without class art", "Shape", "Bevel size (px)",
        "Mirror on the left", "Backing color", "Backing opacity (%)", "Edge color", "Edge opacity (%)",
        "Edge thickness (px)", "Portrait", "Portrait layer", "Size (px)", "Gap (px)", "Artwork opacity (%)", "Portrait X",
        "Portrait Y", "Side", "Height", "Show on party members", "Artwork tint" }) do
        T.truthy(labels[label], "a control: " .. label)
    end
    T.eq(labels["Show on the PvP frames"] ~= nil, os.getenv("PENULTIMATEUI_GAME") ~= "retail", "retail has no PvP frames of ours")
    T.truthy(swept >= 30, "swept " .. swept)
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portraits: a setting reaches the drawing at once", function()
    local _, ns = load({ target = W.ally() })
    local inst = ns.Player.Production
    local f = inst.Frame()
    local box = boxOf(inst)
    local h = box.housing
    local set = ns.Daylight.SetOwn
    set("portraits.housingColor", { 0.2, 0.3, 0.4 })
    sameColor(h.last.well.color, { 0.2, 0.3, 0.4 }, "housing color")
    set("portraits.housingAlpha", 0.5)
    T.eq(h.last.well.alpha, 0.5, "housing opacity")
    set("portraits.edgeSource", "ivory")
    sameColor(h.last.border.color, ns.Style.PORTRAIT.edge.ivory, "ivory")
    set("portraits.edgeSource", "custom")
    set("portraits.edgeColor", { 0.9, 0.1, 0.1 })
    sameColor(h.last.border.color, { 0.9, 0.1, 0.1 }, "custom edge")
    set("portraits.edgeAlpha", 0.4)
    T.eq(h.last.border.alpha, 0.4)
    set("portraits.edgeSize", 3)
    T.eq(h.last.border.size, 3)
    set("portraits.playerAlpha", 0.6)
    near(h.art:GetAlpha(), 0.6, "artwork opacity")
    set("portraits.playerSize", 48)
    local k = f.px.k / REF
    near(box:GetWidth() * f.px.k, math.floor(48 * k + 0.5), "size", 1e-6)
    set("portraits.shape", "square")
    T.eq(h.last.cut, 0, "square")
    set("portraits.playerAlign", "center")
    local size = math.floor(48 * k + 0.5)
    near(select(5, box:GetPoint(1)) * f.px.k, math.floor(-f.px.H / 2 + size / 2 + 0.5), "centered on the body", 1e-6)
    set("portraits.playerSide", "left")
    T.eq(select(1, box:GetPoint(1)), "TOPRIGHT", "moved to the left")
    set("portraits.player", false)
    T.falsy(box:IsShown(), "the player's own switch")
    T.eq(table.concat(stub.errors, "\n"), "")
end)
