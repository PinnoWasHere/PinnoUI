-- The secure group layer the party and raid stand-ins share. A group owns its
-- headers, one unit-factory tile per slot, the click-cast handles, the stand-in,
-- the combat queue and the /dui test wrapper. Each module supplies its layout.
local _, ns = ...
if not ns.ready then return end

local Daylight, Layout = ns.Daylight, ns.Layout
local GroupHeader = {}
ns.GroupHeader = GroupHeader

local function secret(v) return issecretvalue and issecretvalue(v) end

function GroupHeader.Attribute(frame, key)
    local v = frame:GetAttribute(key)
    if not secret(v) then return v end
end
local attribute = GroupHeader.Attribute

-- o: key (layout store, mover and test part), piece (Daylight UI's stand-in), switch
-- (PenUltimate UI's own setting), label (test part), reasons { master (PenUltimate UI's Enabled is off;
-- off when missing), off, refused, slots, cast, preferences, start }, unit(token) (a plain member token or nil), settings(),
-- prepare(s) (true once every slot has its tile), visibility() (driver and why),
-- preference(scope, path) (true when a Daylight UI setting needs a fresh apply),
-- release(tile) (a stopped tile that may owe the client work), sample { show, hide,
-- shown }, changed() (after each apply or stop), portraits (its tiles have clickable portraits), keepUnit (a repeated assignment is a no-op),
-- movers (the group's mover keys when it has more than its own), placed(key) (a mover was
-- placed, nil for all; g.Placed when left out), holder() (the frame the group hangs on).
function GroupHeader.New(o)
    local R = o.reasons
    local g = { headers = {}, tiles = {}, buttons = {}, art = {}, casts = {}, running = false, driving = false,
        why = R.off }
    local watch, preferenceWatch, pending, applying, again, regen
    local testing, partShown, testTicker

    function g.StoodIn() return Daylight.Holds(o.piece) end
    function g.Pending() return pending == true end
    function g.Why() return g.why end
    g.Unit = o.unit
    function g.Available() return g.running and g.driving and g.driving ~= "hide" end
    -- Whether /dui test runs with this group's part ticked.
    function g.Testing() return testing == true and partShown ~= nil and partShown() end

    -- The header passes native bindings to new children. Clique and CliqueForever
    -- need each button separately. Keep a refusal until stop unwinds the whole set.
    function g.Bind(frame)
        if g.casts[frame] == nil then g.casts[frame] = Daylight.ClickCast(frame) or false end
        return g.casts[frame]
    end

    -- One tile for the life of slot i's button. build(i, b, art, unit) returns the
    -- factory instance. The button still controls membership; the tile follows its unit.
    -- Test mode can hide the plain art parent and reveal it even on combat entry.
    -- FrameXML assigns every child again on each header update. With o.keepUnit a repeated
    -- unit is a no-op, and the tile's own roster event follows a new member on the same token.
    -- Without it, a repeated unit swaps the tile again.
    function g.Slot(i, b, build)
        local old = g.buttons[i]
        if old then
            g.tiles[i].SetUnit(nil)
            Daylight.Release(g.casts[old])
            g.casts[old] = nil
        end
        local art = CreateFrame("Frame", nil, b)
        art:SetAllPoints(b)
        if o.portraits then ns.Portrait.PassUnit(b) end
        local tile = build(i, b, art, o.unit(attribute(b, "unit")))
        b:HookScript("OnAttributeChanged", function(_, key, unit)
            if not g.running or g.buttons[i] ~= b or secret(key) or key ~= "unit" then return end
            local token = o.unit(unit)
            if token ~= tile.unit or not o.keepUnit then tile.SetUnit(token) end
        end)
        g.buttons[i], g.tiles[i], g.art[i] = b, tile, art
        return tile
    end

    -- Daylight queues its protected writes itself. A new button can join Clique
    -- immediately, while the next apply waits for combat to end before sizing it.
    function g.Adopt(header)
        g.headers[#g.headers + 1] = header
        header:HookScript("OnAttributeChanged", function(_, key, b)
            if g.running and not secret(key) and type(key) == "string" and key:match("^child%d+$")
                    and not secret(b) and b and g.casts[b] == nil then
                g.Bind(b)
                g.Apply()
            end
        end)
    end

    -- FrameXML may skip initial configuration for children created in combat.
    -- Request every slot once, even solo, so the module dresses them out of combat.
    function g.Fill(header, want)
        if attribute(header, "child" .. want) then return end
        header:SetAttribute("startingIndex", 1 - want)
        header:Show()
        header:Hide()
        header:SetAttribute("startingIndex", 1)
    end

    -- Every header loses its driver, even after a registration that failed part way.
    -- One failing header does not keep the rest registered.
    function g.Pause()
        g.running, g.driving = false, false
        for _, h in ipairs(g.headers) do
            Daylight.Run(UnregisterStateDriver, h, "visibility")
            h:Hide()
        end
    end

    local function preview(relayout)
        if not testTicker or not g.Available() or InCombatLockdown() or not partShown() then
            o.sample.hide()
        elseif relayout or not o.sample.shown() then
            if not Daylight.Run(o.sample.show) then o.sample.hide() end
        end
    end

    local function syncTest()
        if testing and partShown and g.Available() and not InCombatLockdown() then
            -- The public plugin event reports the mode, not individual checkbox
            -- changes. Check our own part only while Daylight is testing.
            testTicker = testTicker or C_Timer.NewTicker(0.2, function() preview(false) end)
        elseif testTicker then
            testTicker:Cancel()
            testTicker = nil
        end
        preview(true)
    end

    -- Draws /dui test's samples again, as they are now, without touching the headers.
    function g.Redraw()
        if g.running then preview(true) end
    end

    -- Remember the mode even while the group is off. The checkbox alone says nothing
    -- about whether a test is running. The preview ticker only runs while enabled.
    ns.me.On("TestModeChanged", function(on)
        testing = not secret(on) and on == true
        if g.running then syncTest() end
    end)

    local function preferenceChanged(scope, path)
        if secret(scope) or secret(path) or type(path) ~= "string" then return end
        if o.preference(scope, path) then g.Apply() end
    end

    -- The headers, their bindings and the stand-in form one lifetime. Losing the
    -- native switch ends the first two without clearing Daylight.Take's yield.
    local function stop(reason, off)
        g.why = reason
        g.Pause()
        syncTest()
        if watch then Layout.Unwatch(watch); watch = nil end
        if preferenceWatch then Daylight.Release(preferenceWatch); preferenceWatch = nil end
        for frame, handle in pairs(g.casts) do
            if handle then Daylight.Release(handle) end
            g.casts[frame] = nil
        end
        for _, tile in ipairs(g.tiles) do
            -- An already stopped tile gets no factory release callback. It can
            -- still owe the client work refused at the previous shutdown.
            if tile.unit then tile.SetUnit(nil) elseif o.release then o.release(tile) end
        end
        for _, key in ipairs(o.movers or { o.key }) do Layout.Active(key, false) end
        if off or Daylight.Holds(o.piece) then Daylight.Give(o.piece) end
    end

    -- The tiles go with Daylight UI's group in its scenes and on a flight, all as one. No path: they have no fade of
    -- their own. Only a tile's plain frame is painted, never the secure button, so a fight brings them back at once.
    local tileOf, shown, fades = {}, {}, false
    local function registerFade()
        if fades then return end
        fades = Daylight.RegisterFade({ key = o.key, whole = true,
            frames = function()
                local n = 0
                for _, tile in ipairs(g.running and g.tiles or {}) do
                    local f = tile.unit and tile.Frame()
                    if f and f.frame:IsVisible() then
                        n = n + 1
                        shown[n], tileOf[f.frame] = f.frame, tile
                    end
                end
                for i = #shown, n + 1, -1 do shown[i] = nil end
                return shown
            end,
            paint = function(frame, a) tileOf[frame].FadePaint(frame, a) end }, "UnitFrames." .. o.key)
    end

    local stood     -- where and how large the holder stood at the last layout (Layout.Stand)
    local moved = false     -- apply runs for a new spot or size

    -- A tile that was hidden, laid out with the hidden parts of a redraw.
    local function layTile(i)
        if g.running then g.tiles[i].SetUnit(o.unit(attribute(g.buttons[i], "unit")), true) end
    end

    local function apply()
        if not ns.IsOn("enabled") then return stop(R.master or R.off, true) end
        if not ns.IsOn(o.switch) then return stop(R.off, true) end
        if not Daylight.Take(o.piece, g.Apply) then return stop(R.refused) end
        if not o.prepare(o.settings()) then return stop(R.slots) end
        for _, h in ipairs(g.headers) do
            if not g.Bind(h) then return stop(R.cast) end
        end
        for _, b in ipairs(g.buttons) do
            if not g.Bind(b) then return stop(R.cast) end
        end
        preferenceWatch = preferenceWatch or ns.me.On("SettingChanged", preferenceChanged)
        if not preferenceWatch then return stop(R.preferences) end
        watch = watch or Layout.Watch(o.movers or { o.key }, o.placed or g.Placed)
        local visibility, why = o.visibility()
        if g.driving ~= visibility then
            for _, h in ipairs(g.headers) do RegisterStateDriver(h, "visibility", visibility) end
            g.driving = visibility
        end
        g.running, g.why = true, why
        registerFade()
        for i, tile in ipairs(g.tiles) do
            if moved and Daylight.Unseen(g.buttons[i]) then
                Daylight.Late(layTile, i)
            else
                tile.SetUnit(o.unit(attribute(g.buttons[i], "unit")), true)
            end
        end
        partShown = partShown or Daylight.RegisterTestPart(o.key, o.label, g.Available)
        syncTest()
        stood = Layout.Stand(o.holder())
    end

    -- The group's mover was placed (key), or every layout may have changed (nil). Daylight UI puts each mover on its spot
    -- again at every General setting, so a group that stands as it was laid out is left as it is.
    function g.Placed(key)
        if key and g.running and stood and Layout.Stand(o.holder()) == stood then return end
        moved = g.running
        g.Apply()
        moved = false
    end

    -- A fight queues a single new read of all preferences, including a late switch
    -- back off. The stand-in itself can synchronously deliver a setting change.
    function g.Apply()
        if InCombatLockdown() then
            if not regen then
                regen = CreateFrame("Frame")
                regen:SetScript("OnEvent", function(self)
                    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
                    g.Apply()
                end)
            end
            pending = true
            regen:RegisterEvent("PLAYER_REGEN_ENABLED")
            return
        end
        pending = false
        if applying then again = true; return end
        applying = true
        local passes = 0
        repeat
            again, passes = false, passes + 1
            if not Daylight.Run(apply) then
                Daylight.Run(stop, R.start)
                break
            end
        until not again or passes >= 3
        applying = false
        if o.changed then o.changed() end
    end

    return g
end

-- == Member state, aggro and auras every group tile shares ==

local Construct, Render, Geometry = ns.Construct, ns.Render, ns.Geometry
local REF = ns.Player.REF

-- The state fills and prediction settings after a module's own rows. Each state channel
-- follows the current health well until edited, and again on reset.
function GroupHeader.MemberProps(prop, DEFAULTS, SETTINGS, follow)
    for _, state in ipairs({ "dead", "ghost", "offline" }) do
        for _, channel in ipairs({ ".color", ".alpha" }) do
            local key, well = "state." .. state .. channel, "well" .. channel
            prop(key, DEFAULTS[well], SETTINGS[well])
            follow.inherits[key] = well
        end
    end

    -- Untouched, each type's highlight has its own color (CueLook); the page's swatch shows the first type's.

    follow.computed["dispelTint.color"] = function(t) return { unpack(t["dispel." .. ns.Style.PARTY.dispel.types[1]], 1, 3) } end
    prop("predictHeals", true, "switch")
    prop("predictAbsorbs", true, "switch")
    prop("predict.look", "daylight", { "daylight", "flat", "glow", "flow" })
    for _, layer in ipairs(ns.Player.PREDICT_LAYERS) do
        prop("predict." .. layer, ns.Style.PREDICTION_V2[layer], "color")
        prop("predict." .. layer .. "Alpha", ns.Style.PREDICTION_V2[layer .. "Alpha"], { lo = 0, hi = 1 })
    end
end

-- The sizes the Power tab holds.
local POWER_SIZE = { stripHeight = true, stripGap = true }

-- A group's sections for Follow global and Reset section (Links.lua), under each of its store ids:
-- its Health, Edges, Rail or Text, and Power tabs. props are its settings, and health the groups its Health tab
-- shows beside the fill, the well and the underline.
function GroupHeader.Sections(ids, props, health)
    local section = { fill = "health", well = "health", underline = "health", rim = "edges", bloom = "edges",
        shadow = "edges", dots = "health", shine = "health", slant = "health", keyline = "edges", plate = "edges", strip = "power", rail = "rail", railText = "rail", name = "text", percent = "text" }
    for _, group in ipairs(health or {}) do section[group] = "health" end
    local keys = { health = { "lean" }, edges = {}, power = {}, rail = {}, text = {} }
    for _, p in ipairs(props) do
        local list = keys[POWER_SIZE[p[1]] and "power" or section[p[2]]]
        if list then list[#list + 1] = p[1] end
    end
    for _, id in ipairs(ids) do
        for name, list in pairs(keys) do
            if #list > 0 then ns.Links.Section(id, name, list) end
        end
    end
end

-- Daylight UI's aura list IDs for a group's rows ("party" or "raid"), passed straight to
-- AuraRow. Daylight matches spells and applies list edits to its holders.
function GroupHeader.List(scope, kind, mode)
    local id = Daylight.Setting("UnitFrames", scope .. ".auras." .. ns.PlayerAuras.ROWS[kind] .. "." .. mode)
    if not secret(id) and type(id) == "string" then return id end
    return mode == "hide" and "hidden" or "none"
end

-- What a row of kind shows: pick, the player's own filter, or under "daylight" Daylight UI's for scope. Every debuff leaves crowd
-- control out while the icon for it shows (cc), as Daylight UI has it. Nil for the rows of me.AuraRow: every buff, or your
-- debuffs, the ones you can dispel and the rest.
function GroupHeader.Which(scope, kind, pick, cc)
    if kind == "cc" then return "cc" end
    if pick == "daylight" then
        pick = Daylight.Setting("UnitFrames", scope .. ".auras." .. ns.PlayerAuras.ROWS[kind] .. ".which")
        if secret(pick) or type(pick) ~= "string" then pick = kind == "buff" and "heals" or "all" end
    end
    if kind == "buff" then return pick ~= "all" and pick or nil end
    if pick == "groups" then return nil end
    return pick == "all" and cc and "notcc" or pick
end

-- Gives snapshot u of settings s what its aura rows show, from Daylight UI's setup scope.
function GroupHeader.Rows(u, s, scope)
    for _, kind in ipairs(ns.PlayerAuras.KINDS) do
        u[kind .. ".hide"], u[kind .. ".only"] = GroupHeader.List(scope, kind, "hide"), GroupHeader.List(scope, kind, "only")
        u[kind .. ".which"] = GroupHeader.Which(scope, kind, s[kind .. ".filter"], s["cc.count"] > 0) or false
    end
end

-- Whether a Daylight UI setting under scope (a pattern) changes what a group's aura rows show.
function GroupHeader.RowSetting(scope, path)
    local row, pick = path:match("^" .. scope .. "%.auras%.(%a+)%.(%a+)$")
    return (row == "buffs" or row == "debuffs" or row == "cc") and (pick == "hide" or pick == "only" or pick == "which")
end

-- Settings CueLook draws differently once the player sets them, even to their default value.
GroupHeader.CUE_TOUCHED = { "dispelTint.color" }

-- The dispel cue's look from settings s: the square by type, its rim, the optional highlight.
function GroupHeader.CueLook(s)
    local colors, tint = {}, {}
    local custom = Layout.Touched(s, "dispelTint.color")
    for _, key in ipairs(ns.Style.PARTY.dispel.types) do
        colors[key] = s["dispel." .. key]
        tint[key] = custom and s["dispelTint.color"] or colors[key]
    end
    return {
        square = { colors = colors, alpha = s["dispel.alpha"] },
        rim = { edge = s["dispelRim.color"], alpha = s["dispelRim.alpha"], px = s["dispelRim.size"] },
        tint = s["dispelTint.on"] and { colors = tint, alpha = s["dispelTint.alpha"] } or nil,
    }
end

-- The other end's slant beside the one that leans lean, cut wide: the two ends run parallel.
function GroupHeader.Tail(cut, lean) return { cut = cut, lean = lean == "bottom" and "top" or "bottom" } end

-- The tile's material: body and bloom follow the class even on a custom health gradient.
-- A state's well spans the whole body. Hide the fill and its stripes even when the client
-- keeps health for an offline or feigning member.
function GroupHeader.Material(r, st, token, state)
    r.fillFrom, r.lean = st.fillFrom, st.lean
    r.tail = GroupHeader.Tail(r.cut, st.lean)
    r.border.color = ns.Style.IdentityRailPigment(st["rim.source"], st["rim.color"], token)
    r.bloom.color = ns.Style.IdentityRailPigment(st["bloom.source"], st["bloom.color"], token)
    if state then
        local key = "state." .. state
        r.well, r.wellAlpha = st[key .. ".color"], st[key .. ".alpha"]
        r.alpha = 0
    end
    r.accents = { fillOnly = true, hatch = { color = st["stripe.color"], pitch = st["stripe.pitch"],
        flip = st.lean == "bottom", alpha = st["fill.grain"] } }
end

-- The aggro stroke, parallel to an outline and laid out with it. box { w, h, cut, shape, mirror }
-- in px is the outline (the health body when left out); mirror false puts the cut on the left
-- (true by default, the group's right-hand cut). A positive offset moves it out, a negative one
-- in. color is the stroke's (st["aggro.color"] when left out). Threat changes only switch this
-- plain layer.
function GroupHeader.Aggro(f, st, box, color)
    GroupHeader.Stroke(f.aggro, f, st, "aggro", box, color or st["aggro.color"], f.text.layer:GetFrameLevel() - 1)
end

-- Aggro's stroke in view, from the settings of st named by key, at a frame level.
function GroupHeader.Stroke(view, f, st, key, box, color, level)
    local m = f.material
    box = box or { w = m.w, h = m.h, cut = m.cut * m.scale, shape = f.health.material.shape, scale = m.scale }
    Render.Raise(view, nil, level)
    local list = Construct.MaterialStrokes(box.w, box.h, box.cut, {
        host = view.id, mirror = box.mirror ~= false, shape = box.shape,
        border = { size = st[key .. ".size"] * box.scale, offset = st[key .. ".offset"] * box.scale,
            alpha = st[key .. ".alpha"] },
    })
    list.mode, list.colors = "owner", { matBorder = color }
    view.strokes = list
    Render.Execute(view, list)
end

-- A group's dispel cue and private aura anchors. o: unit(token) (a plain member token or nil),
-- live() (the group runs and its switches are on), pending() (a layout waits for combat),
-- cue { x, y, follow } (the square's offset from the health body's top left in reference px;
-- follow moves it to the bottom left on a bottom lean).
function GroupHeader.Auras(o)
    local A = {}

    -- Both receivers stay plain, so a size change never has to move a texture the client has locked.
    local function cueAreas(d, f, st)
        local scale = Layout.PxPerUnit() * Layout.Scale(f.frame) / REF
        local function px(n) return Geometry.Px(f.frame, Layout.Px(n, scale)) end
        local a = o.cue
        local size = px(st["dispel.size"])
        d.rimWidth = st["dispelRim.size"] / REF
        local bottom = a.follow and st.lean == "bottom"
        local corner = bottom and "BOTTOMLEFT" or "TOPLEFT"
        d.square:ClearAllPoints()
        d.square:SetPoint(corner, f.health, corner, px(a.x), bottom and px(a.y) or -px(a.y))
        d.square:SetSize(size, size)
        d.tint:SetPoint("LEFT", f.health, "LEFT", 0, 0)
        d.tint:SetSize(px(st.width - st["health.cut"]), px(st["dispelTint.size"]))
    end

    -- A single client-owned slot, independent of row counts or hidden lists.
    -- Never read an aura, its type, or the visibility of a button or texture.
    -- A Settings Preview's fixture gives a container of plain frames (fx.auraBox).
    local function makeCue(d, f, level, fx)
        local ok, box
        if fx then
            ok, box = true, fx.auraBox(f.frame)
        else
            ok, box = Daylight.Guarded(CreateFrame, "AuraContainer", nil, f.frame, "CustomAuraContainerTemplate")
        end
        if not ok or not box then return end
        box:Hide()
        box:EnableMouse(false)
        box:SetFrameLevel(level)
        box:SetPoint("TOPLEFT", f.health, "TOPLEFT", 0, 0)
        box:SetSize(1, 1)
        d.buttons = {}
        local function init(btn)
            btn:EnableMouse(false)
            btn:SetSize(1, 1)
            d.buttons[btn] = Render.DispelCue(btn, d)
        end
        -- Forever's AuraFilters.Raid selects my dispels on this unit. The pin's
        -- RAID_PLAYER_DISPELLABLE includes other dispellers in the group.
        local accepted = Daylight.Guarded(box.AddAuraGroup, box, "dispel", "HARMFUL|RAID", {
            maxFrameCount = 1, initializeFrame = init,
            layout = { layoutIndex = 1, elementWidth = 1, elementHeight = 1, elementSpacing = 0, lineSpacing = 0 },
        })
        if accepted then d.container = box end
    end

    function A.Dispel(f, st, fx, previous)
        local base = f.health:GetFrameLevel()
        if secret(base) or type(base) ~= "number" then return previous end
        local d = previous or { square = CreateFrame("Frame", nil, f.frame), tint = CreateFrame("Frame", nil, f.frame) }
        cueAreas(d, f, st)
        -- Even a slot prepared before the V2 text layer rises needs the final
        -- clearance above text, prediction, materials and the aggro stroke. A private icon, one level
        -- under it, stands over the crowd control icon and its texts, which share the middle.
        d.level = base + Render.MATERIAL_LEVELS.flash + 11
        local was, look, same = d.look, st.cue, ns.PlayerAuras.SameLook
        d.look = look
        if fx and not fx.auraRow then
            local sample = fx.debuff and fx.debuff[1].dispel
            if sample then
                d.square:SetFrameLevel(d.level)
                d.parts = Render.DispelCue(d.square, d, d.parts, sample)
                d.sample = d.parts.square
            end
        elseif not previous then
            makeCue(d, f, d.level, fx)
        elseif d.container and not (same(was.square, look.square) and same(was.rim, look.rim) and same(was.tint, look.tint)) then
            -- The client locks initialized buttons throughout a match, even
            -- between fights. Use the same queue as the factory's other rows.
            local function restyle(btn, p)
                local blocked = btn:IsForbidden()
                if secret(blocked) or blocked ~= false then return end
                Render.DispelCue(btn, d, p)
            end
            local function all()
                for btn, p in pairs(d.buttons) do Daylight.Guarded(restyle, btn, p) end
            end
            if fx then all() else ns.PlayerAuras.After(d, all) end
        end
        return d
    end

    -- The public AuraRow has no private mode. Forever takes one plain parent
    -- per index and paints the icon itself. Only a test tile gets an icon texture.
    local function placePrivate(p, s, r)
        if p.frame ~= s.frame then
            p.frame, p.slots = s.frame, {}
            p.host = CreateFrame("Frame", nil, s.frame)
            p.host:Hide()
            p.host:EnableMouse(false)
            p.host:SetAllPoints(s.frame)
        end
        local st = s.st
        p.alpha = st["private.alpha"]
        p.host:SetAlpha(p.alpha)
        for i = 1, r.count do
            local slot = p.slots[i]
            if not slot then
                slot = CreateFrame("Frame", nil, p.host)
                slot:EnableMouse(false)
                p.slots[i] = slot
            end
            -- Both the client icon and the sample draw over the threat stroke,
            -- one level below the dispel cue, whatever the stroke's footprint.
            if s.dispel then slot:SetFrameLevel(s.dispel.level - 1) end
            slot:ClearAllPoints()
            slot:SetPoint("CENTER", r.name and s.rail or s.frame, r.edge, r.x + (i - 1) * r.step, r.y)
            slot:SetSize(r.size, r.size)
            if st["private.wellAlpha"] > 0 then
                if not slot.well then
                    slot.well = Render.Solid(slot, "BACKGROUND")
                    slot.well:SetAllPoints(slot)
                end
                Render.Paint(slot.well, st["private.color"], st["private.wellAlpha"])
                slot.well:Show()
            elseif slot.well then
                slot.well:Hide()
            end
            -- A fixture names one icon for the first slot, or a list, one for each slot.
            local icon = s.fx and s.fx.private
            if type(icon) == "table" then icon = icon[i] elseif i > 1 then icon = nil end
            if icon then
                if not slot.sample then
                    slot.sample = Render.Icon(slot)
                    slot.sample:SetAllPoints(slot)
                    Render.SetIcon(slot.sample, ns.Media.AURA_SAMPLE[icon])
                    Render.WholeIcon(slot.sample)
                end
                Render.Paint(slot.sample, st["private.sampleColor"])
            end
            slot:Show()
        end
        for i = r.count + 1, #p.slots do p.slots[i]:Hide() end
        p.plan = r
    end

    -- Fades the slots in. They go at once: what they hold may be of a member who left the tile.
    -- The client shows and hides the icons in them by itself and tells no addon.
    local function showPrivate(p)
        if p.host:IsShown() then return end
        ns.Passage.Forget(p.host)
        p.host:SetAlpha(0)
        p.host:Show()
        ns.Passage.Light(p.host, true, function(host, share) host:SetAlpha(p.alpha * share) end, false, "NORMAL")
    end

    -- A removal has no return value. A stopped tile may never refresh, so keep
    -- one retry per row until the client accepts every removal, including rollback.
    local function clearPrivate(p)
        p.unit = nil
        for i, id in pairs(p.ids) do
            if Daylight.Guarded(C_UnitAuras and C_UnitAuras.RemovePrivateAuraAnchor, id) then p.ids[i] = nil end
        end
        if not next(p.ids) then return true end
        if not p.retry then
            p.retry = true
            C_Timer.After(1, function()
                p.retry = nil
                -- A refresh may already have retired or replaced these IDs.
                if not p.unit and next(p.ids) then p.sync() end
            end)
        end
        return false
    end

    local function addPrivate(p, unit, r)
        if not C_UnitAuras or type(C_UnitAuras.AddPrivateAuraAnchor) ~= "function"
                or type(C_UnitAuras.RemovePrivateAuraAnchor) ~= "function" then return end
        for i = 1, r.count do
            local slot = p.slots[i]
            local ok, id = Daylight.Guarded(C_UnitAuras.AddPrivateAuraAnchor, {
                parent = slot, unitToken = unit, auraIndex = i, isContainer = false, showCooldownFrame = true,
                -- Forever sizes the border to width + 5 * scale. Zero keeps it
                -- inside the slot. Omitting the scale leaves the 40-unit default.
                iconInfo = { iconWidth = r.size, iconHeight = r.size, borderScale = 0, iconAnchor = {
                    relativeTo = slot, point = "CENTER", relativePoint = "CENTER", offsetX = 0, offsetY = 0,
                } },
            })
            if not ok or secret(id) or type(id) ~= "number" then
                clearPrivate(p)
                return
            end
            p.ids[i] = id
        end
        p.unit = unit
        showPrivate(p)
    end

    -- A secure assignment can change during combat. Hide mismatched art now
    -- using only the plain wrapper. Reconcile the latest token and layout after
    -- all locks, or let a pending apply read the final switch and settings.
    function A.SyncPrivate(s)
        local p, r = s.private, s.plan and s.plan.private
        local unit = r and r.count > 0 and o.unit(s.unit)
        if unit and not s.fx then
            local visible = s.button and s.button:IsVisible()
            -- Daylight saves switches before dispatching the after-combat callback.
            if secret(visible) or visible ~= true or not o.live() then unit = nil end
        end
        if not p then
            if not unit then return end
            p = { ids = {}, sync = function() A.SyncPrivate(s) end }
            s.private = p
        end
        local same = unit and p.unit == unit and p.frame == s.frame and p.plan.size == r.size and p.plan.count == r.count
        if same and (p.plan == r or not InCombatLockdown()) then
            -- Moving our plain parents needs no new registrations. Keep them
            -- beside the public rows between fights, even during a match.
            if p.plan ~= r then placePrivate(p, s, r) end
            showPrivate(p)
            return
        end
        if p.host then p.host:Hide() end
        if not unit and not next(p.ids) then return end
        if s.fx then
            placePrivate(p, s, r)
            showPrivate(p)
            return
        end
        if ns.PlayerAuras.Restricted() then
            ns.PlayerAuras.After(p, p.sync)
            return
        end
        if not clearPrivate(p) then return end
        -- A vacated tile is already stopped and may get no further Hide call.
        -- Only new registrations can wait for a pending layout.
        if not unit or o.pending() then return end
        if p.plan ~= r then placePrivate(p, s, r) end
        addPrivate(p, unit, r)
    end

    -- The tile's aura set, its hooks named by the description.
    function A.Set(tile)
        return ns.PlayerAuras.For(tile.key, tile.unit, tile.description.auraRules, A).Set()
    end

    -- The secure header can hide a button without clearing its unit. Watch the
    -- button, so hiding just the preview's live art keeps the IDs ready.
    function A.Watch(tile, b, current)
        local set = A.Set(tile)
        set.button = b
        local function visibility()
            if current() then A.SyncPrivate(set) end
        end
        b:HookScript("OnShow", visibility)
        b:HookScript("OnHide", visibility)
    end

    return A
end

-- == The rows' icon look (Study 041-C B Quiet Helpful; docs/tasks/p2-group-auras.yaml) ==
--
-- Daylight UI builds the live icons of a member's rows (me.AuraRow). PenUltimate UI paints them
-- after each of Daylight UI's paints through a public "aura" painter that claims nothing and
-- returns at once for any button outside a PenUltimate UI row. A debuff's edge and halo stay the
-- client's and Daylight UI's.

-- The look from settings s, or false while the Quiet look is off.
function GroupHeader.AuraLook(s)
    if not s["auraLook.on"] then return false end
    return {
        edge = { color = s["auraEdge.color"], alpha = s["auraEdge.alpha"], size = s["auraEdge.size"] },
        back = { color = s["auraBack.color"], alpha = s["auraBack.alpha"], size = s["auraBack.size"] },
        shadow = { color = s["auraShadow.color"], alpha = s["auraShadow.alpha"], size = s["auraShadow.size"],
            drop = s["auraShadow.drop"] },
        ink = { color = s["auraInk.color"], alpha = s["auraInk.alpha"], buffTime = s["auraInk.buffTime"],
            debuffTime = s["auraInk.debuffTime"], count = s["auraInk.count"],
            font = s["auraInk.font"], outline = s["auraInk.outline"] },
        paper = s["auraLook.style"] == "paper" and {} or nil,
    }
end

-- Value v into out as strings, a table's keys in order.
local function spell(out, v)
    if type(v) ~= "table" then
        out[#out + 1] = tostring(v)
        return
    end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(keys) do
        out[#out + 1] = tostring(k)
        spell(out, v[k])
    end
end

-- The same with each row's Paper tags look (PlayerAuras.MemberPaper) from the laid out member st, and that as one string (sig): every
-- row of every member compares it.
function GroupHeader.MemberLook(s, st)
    local look = GroupHeader.AuraLook(s)
    if look and look.paper then
        for _, kind in ipairs(ns.PlayerAuras.KINDS) do look.paper[kind] = ns.PlayerAuras.MemberPaper(st, kind) end
        local out = { "paper" }
        spell(out, look.paper)
        look.sig = table.concat(out, ";")
    end
    return look
end

-- A look's values as one string, so a layout that changes nothing re-dresses nothing.
local function signature(look)
    if not look then return "off" end
    if look.sig then return look.sig end
    local out = {}
    for _, part in ipairs({ "edge", "back", "shadow", "ink" }) do
        for _, key in ipairs({ "color", "alpha", "size", "drop", "buffTime", "debuffTime", "count", "font", "outline" }) do
            local v = look[part][key]
            if type(v) == "table" then v = table.concat(v, ",") end
            out[#out + 1] = tostring(v)
        end
    end
    return table.concat(out, ";")
end

local Icons = {}
GroupHeader.AuraIcons = Icons

-- container -> { set, kind, scale, edge, sig, stamp }; container -> { button -> what the look made and changed }.
-- scale is the container's effective scale at its last full dressing: the outline, shadow and
-- backing are whole physical px, so a new scale owes the row a new dressing. edge is the scale its
-- icon borders were last asked for at. sig is the look it follows (signature), stamp the style (stampOf).
local rows = setmetatable({}, { __mode = "k" })
local made = setmetatable({}, { __mode = "k" })
local painter
local dispels = 0   -- counts the changes of Daylight UI's dispel colors

local function lookOf(entry)
    local st = entry.set.st
    return st and st.auraLook or false
end

-- A button in its row's look: the time and stack sizes first, in Daylight UI's font of now, then the look over them.
-- base: Daylight.GroupAuras.TextBase's.
local function dress(entry, btn, q, base)
    local p = q.parts
    if not p then return end
    local GA, buff, look = Daylight.GroupAuras, entry.kind == "buff", lookOf(entry)
    local paper, r = look and look.paper and look.paper[entry.kind], entry.set.plan and entry.set.plan[entry.kind]
    local o = { icon = p.icon, shade = p.shade, cd = p.cooldown, time = p.duration, count = p.count, over = p.over, buff = buff,
        w = r and r.w, h = r and r.h }
    if paper and p.icon and r then
        Render.GroupAuraLook(btn, q, { buff = buff, base = base }, nil)
        if p.border then
            if not q.paperShell then
                local a = p.border:GetAlpha()
                q.paperShell = { secret(a) and 1 or a }
            end
            p.border:SetAlpha(0)
        end

        -- The halo would stand out past the ink. The client shows what it holds, so it gives the halo back first. An edge lies
        -- under the ink.

        if p.halo then
            if btn.RemoveDispelTypeTexture then Daylight.Guarded(btn.RemoveDispelTypeTexture, btn, p.halo) end
            p.halo:Hide()
        end
        ns.AuraPaper.Dress(btn, q, o, paper)
        return
    end
    if q.paper and q.paper.on then
        ns.AuraPaper.Away(btn, q, o)
        if q.paperShell and p.border then p.border:SetAlpha(q.paperShell[1]) end
        q.paperShell = nil
    end
    local size, time, count = entry.set.fx and GA.Font or GA.SizeText, GA.TextSizes(ns.PlayerAuras.ROWS[entry.kind])
    if look then time, count = buff and look.ink.buffTime or look.ink.debuffTime, look.ink.count end
    if p.duration and time then size(p.duration, time) end
    if p.count and count then size(p.count, count) end
    Render.GroupAuraLook(btn, q, { buff = buff, time = p.duration, count = p.count, shell = buff and p.border or nil,
        base = base }, look or nil)
end

-- A frame's effective scale, nil when it cannot be read.
local function scaleOf(frame)
    local ok, es = Daylight.Guarded(frame.GetEffectiveScale, frame)
    if ok and not secret(es) and type(es) == "number" then return es end
end

-- Whether scale at is another than was, nil for unknown. A preview's stage gives one scale with a rounding error.
local function rescaled(at, was)
    if not (at and was) then return at ~= was end
    return math.abs(at - was) > 1e-6 * was
end

-- me.AuraRow builds a row's first buttons before PenUltimate UI gets its holder, so the painter keeps
-- the parts of every container's buttons until its row is tracked: container -> { button -> parts }.
local seen = setmetatable({}, { __mode = "k" })

local function entryOf(list, btn)
    local q = list[btn]
    if not q then
        q = {}
        list[btn] = q
    end
    return q
end

-- A border drawn again takes every type color from the client, Paper tags' too, so its next dressing hands them over again.
local function lost(q)
    if q.paper then q.paper.drawn = nil end
end

-- Containers whose painted buttons owe a dressing, done in one pass once restrictions lift.
-- A container with no painted button owes nothing: Daylight UI paints it later.
-- A Settings Preview's row is of plain frames, so it is dressed at once.
local owed = setmetatable({}, { __mode = "k" })
local owe

-- A button of a row that was hidden, dressed with the hidden parts of a redraw.
local function dressLate(box, btn)
    local entry, q = rows[box], made[box] and made[box][btn]
    if not (entry and q) then return end
    if ns.PlayerAuras.Restricted() then return owe(box) end
    Daylight.Guarded(dress, entry, btn, q, Daylight.GroupAuras.TextBase())
end

local function redress(box)
    local entry = rows[box]
    if not entry then return end
    entry.scale = scaleOf(box)
    if not entry.set.fx and Daylight.Unseen(box) then
        for btn in pairs(made[box]) do Daylight.Late(dressLate, box, btn) end
        return
    end
    local base = Daylight.GroupAuras.TextBase()
    for btn, q in pairs(made[box]) do Daylight.Guarded(dress, entry, btn, q, base) end
end
local function settle()
    for box in pairs(owed) do
        owed[box] = nil
        redress(box)
    end
end
function owe(box)
    if not next(made[box]) then return end
    if rows[box].set.fx then return redress(box) end
    owed[box] = true
    ns.PlayerAuras.After("groupAuraLook", settle)
end

-- Button btn of tracked row container box has parts (its duration, count and border): a new one is dressed now. A known
-- one had its border drawn again, which leaves the look standing, but for Paper tags, whose icon and rim that border moved.
-- Its row's own dressing covers the rest.
local function take(box, btn, parts)
    local entry, q = rows[box], entryOf(made[box], btn)
    if q.parts == parts then
        if not (q.paper and q.paper.on) or q.paper.drawn and ns.AuraPaper.Stands(q, parts.icon) then return end

        lost(q)

        -- A row its set keeps for later is dressed as it is shown again: the set's look of now is another row's.

        local row = entry.set[entry.kind]
        if row and row.container == box then
            dress(entry, btn, q, Daylight.GroupAuras.TextBase())
        else
            entry.sig = nil
        end
        return
    end
    q.parts = parts
    dress(entry, btn, q, Daylight.GroupAuras.TextBase())
    if rescaled(scaleOf(box), entry.scale) then owe(box) end
end

-- Daylight UI's paint of any aura button. Ours are the buttons of a tracked row's container. A Settings
-- Preview's are dressed by its own draws alone (Icons.Take, Icons.Refresh), at its live frame's scale.
local function paint(btn, parts)
    if type(parts) ~= "table" then return end
    local ok, box = Daylight.Guarded(btn.GetParent, btn)
    if not ok or type(box) ~= "table" then return end
    local entry = rows[box]
    if not entry then
        local typed, what = Daylight.Guarded(box.GetObjectType, box)
        if typed and what == "AuraContainer" then
            seen[box] = seen[box] or setmetatable({}, { __mode = "k" })
            seen[box][btn] = parts
        end
        return
    end
    if not entry.set.fx then take(box, btn, parts) end
end

-- A Settings Preview's new button, dressed at once.
function Icons.Take(box, btn, parts)
    if rows[box] then take(box, btn, parts) end
end

-- Counts the changes of what set S's row of kind draws from Daylight UI's style, a debuff's dispel colors too. A
-- preview's also counts the class picked.
local function stampOf(S, kind)
    if S.fx then return ns.WorkspacePreview.ClassStamp() end
    return ns.PlayerAuras.StyleCount() + (kind ~= "buff" and dispels or 0)
end

-- Brings row container box to its set's look, its scale and Daylight UI's style of now. A live row's buttons change
-- once restrictions lift. A row just made has its borders already.
local function follow(box)
    local entry = rows[box]
    local S = entry.set
    local sig, stamp, at = signature(S.st and S.st.auraLook), stampOf(S, entry.kind), scaleOf(box)
    local paper = sig:find("^paper") ~= nil

    -- Leaving Paper tags, the icons take Daylight UI's own border and halo back before the other look. A live row that
    -- stays in them hides that border, so it is not drawn again.

    local stays = entry.paper == true and paper and not S.fx
    local restyled = entry.stamp ~= stamp or entry.paper == true and not paper
    entry.paper = paper
    if not restyled and entry.sig == sig and not rescaled(at, entry.scale) then return end
    if not stays and (restyled or entry.edge and rescaled(at, entry.edge)) then
        (S.fx and box.Reborder or Daylight.GroupAuras.Reborder)(box)
        if S.fx then for _, q in pairs(made[box]) do lost(q) end end
    end
    entry.sig, entry.stamp, entry.edge = sig, stamp, at
    owe(box)
end

-- The rows set S shows. One it keeps for later follows as it is shown again.
function Icons.Refresh(S)
    for _, kind in ipairs(ns.PlayerAuras.KINDS) do
        local box = S[kind] and S[kind].container
        if rows[box] then follow(box) end
    end
end

-- A member row's holder from Daylight.AuraRow (kind "buff", "debuff" or "cc") belongs to set S. Its buttons
-- painted before now are dressed by the set's next Refresh, once the row has its final scale.
-- The first live row starts the painter and hears Daylight UI's style and dispel colors change, which leaves aura
-- icons out.
function Icons.Track(S, kind, row)
    local box = type(row) == "table" and row.container
    if type(box) ~= "table" then return end
    if painter == nil and not S.fx then
        painter = Daylight.GroupAuras.Paint(paint) or false
        ns.PlayerAuras.OnStyle(Icons.Repaint)
        Daylight.GroupAuras.OnDispelColors(function()
            dispels = dispels + 1
            Icons.Repaint()
        end)
    end
    if rows[box] then return end
    rows[box], made[box] = { set = S, kind = kind, stamp = stampOf(S, kind) }, setmetatable({}, { __mode = "k" })
    for btn, parts in pairs(seen[box] or {}) do entryOf(made[box], btn).parts = parts end
    seen[box] = nil
end

-- Daylight UI's style or dispel colors changed: every live row in use follows. A preview's does with its page's next
-- draw.
function Icons.Repaint()
    for box, entry in pairs(rows) do
        local row = not entry.set.fx and entry.set[entry.kind]
        if row and row.container == box then follow(box) end
    end
end

-- For the tests and the probe: the look state of a row container's painted buttons.
function Icons.Made(container) return made[container] end
