local stub = require("stub")
local CW = require("cdmworld")

-- The Cooldown Manager's icons in the action bars' shape (Study 071; PenUltimateUI/ActionBars/CooldownKeys.lua, Daylight.Cooldowns), on Daylight UI's
-- Cooldown Manager and the game's own viewers.

local SHOUT, REND, BLOCK, RAGE, WALL, OVERPOWER = 6673, 772, 2565, 2687, 871, 7384
local RAGE_BUFF = 29131   -- Bloodrage puts this one on you

local STANCES = { 2457, 71, 2458 }   -- Battle, Defensive, Berserker

-- Retail's rows are a spec's own: Arms has Avatar for Bloodrage and Die by the Sword for Shield Wall.
if os.getenv("PENULTIMATEUI_GAME") == "retail" then
    SHOUT, RAGE, RAGE_BUFF, WALL = REND, 107574, 107574, 118038
    STANCES = { 386164, 386208, 386196 }
end
local ESSENTIAL, UTILITY, BUFFS = 0, 1, 2

-- set: the action bar settings to change before the look goes on.
local function world(set)
    stub.neverSecretAuras = {}
    local DUI, ns = stub.LoadPlugin({ module = true, actionbars = true, before = function()
        stub.SetUnits({ player = { name = "Me", class = "WARRIOR", friend = true }, target = { name = "Boar", reaction = 2 } })
        CW.Install({ with = SHOUT, known = { SHOUT, REND, BLOCK, RAGE, WALL, OVERPOWER }, showAll = true })
    end })
    stub.RunTimers()
    DUI.DB.General().motion = false
    for k, v in pairs(set or {}) do ns.mod.db.actionbars[k] = v end
    ns.mod.db.actionbars.enabled = true
    ns.ActionBars.Apply()
    stub.RunTimers()
    return DUI, ns, stub.actionbars
end

local function pass(AB) AB.CdmData.Changed(); AB.CdmRows.Refresh(); stub.RunTimers() end

-- The game's icon of spell, held in Daylight UI's layout, and its pieces. The fake client tells no frame of its new size.
local function placed(AB, spell)
    local id = CW.ID(spell, ESSENTIAL) or CW.ID(spell, UTILITY)
    AB.CdmData.AddPiece(AB.CdmData.Current(), id, "icon", 0, 0)
    pass(AB)
    local item = CW.Item(id)
    AB.Cooldowns.Place(item)
    return item, AB.Cooldowns.Parts(item), id
end

local function near(t, c, msg)
    local r, g, b = t:GetVertexColor()
    for i, v in ipairs({ r, g, b }) do T.near(v, c[i], 1e-3, msg) end
end
local function offset(t, i) return ((rawget(t, "__vertexOffsets") or {})[i] or { 0, 0 }) end
local function clean() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

T.test("cooldown keys: an icon has the action bars' shape, line, ink and sweep", function()
    local _, ns, AB = world()
    local item, st = placed(AB, REND)
    T.truthy(st.shape, "shaped")
    local wide = item:GetWidth() * ns.Style.KEYS.lean.wide
    local across = (item:GetWidth() + 2 * wide) / ns.Geometry.Px(item, 1)
    local art = ns.Media.Nearest(ns.Media.KEYS.lean, across - 8)
    T.eq(st.shapeOuter:GetTexture(), ns.Media.Nearest(ns.Media.KEYS.lean, across).file)
    near(st.shapeOuter, ns.Style.COMIC.white, "line")
    near(st.shapeBand, ns.Style.COMIC.ink, "ink")
    T.near(offset(item.Icon, 1)[1], -wide, 1e-6, "the picture is as wide as the shape")
    T.near(offset(item.Icon, 1)[2], wide * item:GetHeight() / item:GetWidth(), 1e-6, "and keeps its proportions")
    T.eq(rawget(item.Cooldown, "__swipeTexture") or art.sweep, art.sweep)
    T.eq(AB.Skin.LookFor("cdm").shape, "square", "the shared look keeps its own shape for bars")
    clean()
end)

T.test("cooldown keys: a running buff turns the line gold and shows the tab, and both go when it ends", function()
    local _, ns, AB = world()
    local item, st = placed(AB, RAGE)
    near(st.shapeOuter, ns.Style.COMIC.white, "before")
    CW.Aura("player", RAGE_BUFF); stub.RunTimers()
    near(st.shapeOuter, ns.Style.COMIC.gold, "up")
    local fs = item.Cooldown:GetCountdownFontString()
    local _, at, point = fs:GetPoint(1)
    T.eq(at, item)
    T.eq(point, "BOTTOMLEFT", "the time is on the tab")
    T.eq(fs:GetFont(), ns.Media.FontFile(ns.Media.NAME), "in small letters")
    T.eq(ns.CooldownKeys.Swipe(item.Cooldown), ns.Media.COMIC.clear, "and the picture stays clear")
    CW.Unaura("player", RAGE_BUFF); stub.RunTimers()
    near(st.shapeOuter, ns.Style.COMIC.white, "over")
    T.eq(select(2, fs:GetPoint(1)), item.Cooldown, "the time is back in the middle")
    T.eq(fs:GetFont(), ns.Media.FontFile(ns.Media.DISPLAY), "in the comic letters")
    clean()
end)

T.test("cooldown keys: a glow is rays and a gold line, never Daylight UI's square ring", function()
    local _, ns, AB = world()
    local item = placed(AB, REND)
    for _, style in ipairs({ "ring", "bracket" }) do
        AB.CdmEffects.ButtonOf(item).glowStyle = style
        AB.CdmEffects.SetGlow(item, true)
        local g = AB.CdmEffects.GlowFrame(item)
        T.truthy(g:IsShown(), style)
        for _, p in pairs(g.parts) do T.eq(p.holder:GetAlpha(), 0, style .. ": the ring is out of sight") end
        local rays = 0
        local function count(f)
            for _, t in ipairs({ f:GetRegions() }) do
                if t.GetTexture and tostring(t:GetTexture()):find("Rays-", 1, true) then rays = rays + 1 end
            end
            for _, c in ipairs({ f:GetChildren() }) do count(c) end
        end
        count(g)
        T.eq(rays, 2, style .. ": rays and their ink")
        AB.CdmEffects.SetGlow(item, false)
        stub.Advance(1)
    end
    clean()
end)

T.test("cooldown keys: ready and going on cooldown leave no square light and lay nothing out", function()
    local DUI, ns, AB = world()
    local item = placed(AB, REND)
    local swept, w = 0, item:GetWidth()
    local sweep = DUI.Motion.Sweep
    DUI.Motion.Sweep = function(...) swept = swept + 1; return sweep(...) end
    AB.CdmEffects.Sweep(item)
    AB.CdmEffects.Dip(item)
    DUI.Motion.Sweep = sweep
    T.eq(swept, 0)
    T.eq(item:GetWidth(), w)
    clean()
end)

T.test("cooldown keys: a strike's time runs out along the shape, and its line survives the look going off", function()
    local _, ns, AB = world()
    local item = placed(AB, OVERPOWER)
    AB.CdmWindow.Set(item, OVERPOWER, true, "icon")
    local p = AB.CdmWindow.Parts(item)
    T.truthy(p and p.trace, "the strike has a line")
    local ours = p.trace
    stub.RunOnUpdate(AB.CdmWindow.driver, 0.1)
    ns.mod.db.actionbars.cdm = false
    ns.ActionBars.Apply(); stub.RunTimers()
    T.truthy(p.trace and p.trace ~= ours, "Daylight UI's own line is back")
    stub.RunOnUpdate(AB.CdmWindow.driver, 0.1)
    clean()
end)

T.test("cooldown keys: the settings preview shows an icon for each setting, and its flash plays as it changes", function()
    local _, ns = world()
    local BP = ns.WorkspaceBarPreview
    ns.Workspace.Open("actionbars")
    stub.RunTimers()
    local icons = BP.Icons()
    T.truthy(icons and icons.holder:IsShown(), "drawn")
    for i, b in ipairs(icons.buttons) do T.truthy(ns.CooldownKeys.Has(b), "icon " .. i) end
    near(icons.pieces[1].shapeOuter, ns.Style.COMIC.white, "at rest")
    near(icons.pieces[4].shapeOuter, ns.Style.COMIC.gold, "its buff on you")

    local flashed, flash = 0, ns.CooldownKeys.Flash
    ns.CooldownKeys.Flash = function(...) flashed = flashed + 1; return flash(...) end
    ns.Daylight.SetOwn("actionbars.raySize", 0.5); ns.Workspace.Preview()
    T.eq(flashed, 0, "another setting")
    ns.Daylight.SetOwn("actionbars.flashAlpha", 0.3); ns.Workspace.Preview()
    T.eq(flashed, 1, "its own")
    ns.CooldownKeys.Flash = flash

    -- A strike's line has a side more on a cut corner.

    for _, style in ipairs({ "cut", "lean" }) do
        ns.Daylight.SetOwn("actionbars.style", style); ns.Workspace.Preview()
        clean()
    end
    ns.Daylight.SetOwn("actionbars.style", "page"); ns.Workspace.Preview()
    T.falsy(icons.holder:IsShown(), "a look with no shape has none")
    clean()
end)

T.test("cooldown keys: a ready icon's light reaches the opacity set, and goes", function()
    local DUI, ns, AB = world({ flashAlpha = 0.5 })
    DUI.DB.General().motion = true
    local item = placed(AB, REND)
    local step
    local tween = ns.Daylight.Cooldowns.Tween
    ns.Daylight.Cooldowns.Tween = function(F, _, f) step = function(p) f(p); return F.frame:GetAlpha(), F.frame:IsShown() end end
    T.truthy(ns.CooldownKeys.Flash(item))
    ns.Daylight.Cooldowns.Tween = tween
    T.near(step(0), 0, 1e-6)
    T.near(step(0.5), 0.5, 1e-6)
    T.falsy(select(2, step(1)), "gone")
    clean()
end)

T.test("cooldown keys: the key sits on a tag, which goes when the key does", function()
    local DUI, ns, AB = world()
    local item, _, id = placed(AB, REND)
    AB.CdmData.SetLook(AB.CdmData.Current(), id, "keyShown", true)
    local text = AB.Cooldowns.KeyText
    AB.Cooldowns.KeyText = function(block) return "C-A", block.iconText or {} end
    AB.Cooldowns.PaintKey(item, AB.CdmRows.BlockOf(item), "Rend", id)
    AB.Cooldowns.KeyText = text
    local l = AB.Cooldowns.KeyLabel(item)
    T.eq(l.text:GetText(), "C-A")
    T.eq(l.text:GetPoint(1), "TOPLEFT")
    local function tags()
        local n = 0
        for _, t in ipairs({ l:GetRegions() }) do if t:GetObjectType() == "Texture" and t:IsShown() then n = n + 1 end end
        return n
    end
    T.eq(tags(), 3, "fill, ink and edge")
    l.text:SetText("")
    T.eq(tags(), 0)
    clean()
end)

-- The client locks a buff's button once it is made.
T.test("cooldown keys: a buff's own icon is dressed as the client makes it", function()
    local _, ns, AB = world()
    local h = AB.CdmAuras.Acquire(CW.ID(WALL, BUFFS), _G.UIParent, true, 40)
    stub.RunTimers()
    T.truthy(h.underShape.shape, "the missing buff's icon")
    near(h.underShape.shapeOuter, ns.Style.COMIC.white, "has the plain line")
    local n = 0
    for btn, parts in pairs(h.parts) do
        n = n + 1
        T.truthy(ns.CooldownKeys.Has(parts.box), "dressed")
        near(parts.shapeOuter, ns.Style.COMIC.gold, "the buff's line")
        T.eq(select(3, parts.cd:GetCountdownFontString():GetPoint(1)), "BOTTOMLEFT", "its time is on the tab")
        T.eq(btn:GetWidth(), 40)
    end
    T.truthy(n > 0, "the client made its button")
    clean()
end)

-- What hangs on a button the client keeps secret has a secret size.
T.test("cooldown keys: a buff's own icon is dressed while the game keeps its size secret", function()
    local DUI, ns, AB = world()
    local shell, held = DUI.Style.Shell, 0
    DUI.Style.Shell = function(box, ...)
        if rawget(box, "__inAura") then
            held = held + 1
            stub.HeldSecret(box)
        end
        return shell(box, ...)
    end
    local h = AB.CdmAuras.Acquire(CW.ID(WALL, BUFFS), _G.UIParent, true, 40)
    stub.RunTimers()
    DUI.Style.Shell = shell
    T.truthy(held > 0, "fixture: the size is secret")
    clean()
    for _, parts in pairs(h.parts) do
        T.truthy(ns.CooldownKeys.Has(parts.box), "dressed")
        near(parts.shapeOuter, ns.Style.COMIC.gold, "the buff's line")
        T.truthy(DUI.IsSecret(parts.box:GetWidth()), "the frame answers as the game does again")
    end
end)

-- Where an icon's picture, mask, line, background and time are drawn. The picture is as wide as the shape.
local function drawn(ns, item, st, size, what)
    T.truthy(st.shape and ns.CooldownKeys.Has(item), what .. ": dressed")
    local out = { offset(item.Icon, 1)[1], offset(item.Icon, 1)[2] }
    T.near(out[1], -size * ns.Style.KEYS.lean.wide, 1e-6, what .. ": the picture")
    for _, key in ipairs({ "shapeMask", "shapeOuter", "shapeBand", "shapeBg", "shapeHole", "shapeShadow" }) do
        for i = 1, 2 do
            local _, at, _, x, y = st[key]:GetPoint(i)
            T.eq(at, item, what .. ": " .. key .. " is on the icon")
            out[#out + 1], out[#out + 2] = x, y
        end
        out[#out + 1] = st[key]:GetTexture()
    end
    clean()
    return out
end

T.test("cooldown keys: an icon keeps filling its frame as the game hides its size, and a new one does from the start", function()
    local _, ns, AB = world()
    local item, st = placed(AB, REND)
    local size = item:GetWidth()
    local want = drawn(ns, item, st, size, "before")
    stub.HeldSecret(item)
    AB.Cooldowns.Place(item)
    T.deq(drawn(ns, item, st, size, "hidden"), want, "the same with its size hidden")

    stub.HeldSecret(item, false)
    ns.mod.db.actionbars.cdm = false
    ns.ActionBars.Apply(); stub.RunTimers()
    stub.HeldSecret(item)
    ns.mod.db.actionbars.cdm = true
    ns.ActionBars.Apply(); stub.RunTimers()
    T.deq(drawn(ns, item, st, size, "new"), want, "the same on a new one")
end)

-- An icon of Daylight UI's own: a totem's, or a spell the game has no icon of.
T.test("cooldown keys: Daylight UI's own icon made with its size hidden fills its frame at once, at the layout's size", function()
    local _, ns, AB = world()
    local D, make = AB.CdmData, _G.CreateFrame
    local set = D.Current()
    D.AddPiece(set, "mainhand", "icon", 0, 0)
    _G.CreateFrame = function(kind, name, parent, ...)
        local f = make(kind, name, parent, ...)
        if type(parent) == "table" and parent == _G["DaylightUICdmPiece" .. D.CurrentIndex() .. "_mainhand"] then stub.HeldSecret(f) end
        return f
    end
    AB.CdmRows.Refresh(); stub.RunTimers()
    local piece = _G["DaylightUICdmPiece" .. D.CurrentIndex() .. "_mainhand"]
    local item = AB.CdmOwn.Acquire("mainhand", piece)
    _G.CreateFrame = make
    T.truthy(ns.DUI.IsSecret(item:GetWidth()), "fixture: hidden from the first moment")
    local st, size = AB.Cooldowns.Parts(item), select(2, D.Dims(set, "mainhand"))
    local made = drawn(ns, item, st, size, "made")
    stub.HeldSecret(item, false)
    item:SetSize(size, size)
    AB.Cooldowns.Place(item)
    T.deq(drawn(ns, item, st, size, "its size known"), made, "the same once the game says its size")
end)

T.test("cooldown keys: an icon the layout does not hold waits for its size with no error", function()
    local _, ns, AB = world()
    local f = CreateFrame("Frame", nil, UIParent)
    f.Icon = f:CreateTexture(nil, "ARTWORK")
    f:SetSize(40, 40)
    stub.HeldSecret(f)
    AB.Cooldowns.SkinItem(f)
    clean()
    T.isnil(AB.Cooldowns.Parts(f).shape, "Daylight UI's square icon")
    stub.HeldSecret(f, false)
    AB.Cooldowns.Place(f)
    clean()
    T.truthy(ns.CooldownKeys.Has(f), "dressed once the game says its size")
end)

T.test("cooldown keys: a weapon's enchant says which hand", function()
    local _, ns, AB = world()
    for id, hand in pairs({ mainhand = "MH", offhand = "OH" }) do
        local h = AB.CdmAuras.Acquire(id, _G.UIParent, true, 40)
        AB.CdmAuras.Resize(h, 38)
        stub.RunTimers()
        local found = 0
        local function look(f)
            for _, r in ipairs({ f:GetRegions() }) do
                if r:GetObjectType() == "FontString" and r:GetText() == hand then found = found + 1 end
            end
            for _, c in ipairs({ f:GetChildren() }) do look(c) end
        end
        look(h)
        T.truthy(found > 0, hand)
    end
    clean()
end)

T.test("cooldown keys: the switch, a look with no shape and the bars' own switch each give Daylight UI's icon back", function()
    local _, ns, AB = world()
    local item, st = placed(AB, REND)
    local DB = ns.mod.db.actionbars
    local font = AB.Cooldowns.Parts(item) and item.Cooldown:GetCountdownFontString()
    for key, value in pairs({ cdm = false, style = "plain", enabled = false }) do
        local was = DB[key]
        DB[key] = value
        ns.ActionBars.Apply(); stub.RunTimers()
        T.isnil(st.shape, key)
        T.eq(offset(item.Icon, 1)[1], 0, key .. ": the picture")
        T.falsy(ns.CooldownKeys.Has(item), key)
        T.eq(font:GetPoint(1), "CENTER", key)
        DB[key] = was
        ns.ActionBars.Apply(); stub.RunTimers()
        T.truthy(st.shape, key .. " back on")
    end
    clean()
end)

T.test("cooldown keys: a fight's buff changes draw no icon again", function()
    local _, ns, AB = world()
    placed(AB, REND)
    local n, dress = 0, ns.CooldownKeys.Dress
    ns.CooldownKeys.Dress = function(...) n = n + 1; return dress(...) end
    for _ = 1, 5 do
        CW.Aura("player", WALL); stub.RunTimers()
        CW.Unaura("player", WALL); stub.RunTimers()
    end
    ns.CooldownKeys.Dress = dress
    print("dressed " .. n)
    T.truthy(n <= 10, "dressed " .. n .. " times")
    clean()
end)

-- Daylight UI lends an octagon to a shape PenUltimate UI draws itself, so its art on a piece means the icon was not dressed.
local function shapeArt(st)
    local out = {}
    for _, key in ipairs({ "shapeMask", "shapeHole", "shapeShadow", "shapeOuter", "shapeBand", "shapeBg" }) do
        out[#out + 1] = tostring(st[key]:GetTexture()):match("[^\\/]+$")
    end
    return table.concat(out, " ")
end

T.test("cooldown keys: every size the slider allows has PenUltimate UI's shape, on each kind of icon", function()
    for style, name in pairs({ lean = "KeyLean", cut = "KeyCut" }) do
        local _, _, AB = world({ style = style })
        local item, st, id = placed(AB, REND)
        local h = AB.CdmAuras.Acquire(CW.ID(WALL, BUFFS), _G.UIParent, true, 40)
        stub.RunTimers()
        local set, widths = AB.CdmData.Current(), {}
        for size = 16, 64 do
            set.chains[id] = { look = { size = size } }
            pass(AB)
            AB.Cooldowns.Place(item)
            AB.CdmAuras.Resize(h, size); stub.RunTimers()
            widths[item:GetWidth()] = true
            local kinds = { item = st, missing = h.underShape }
            for _, parts in pairs(h.parts) do kinds.buff = parts end
            T.truthy(kinds.buff, "the client made its button")
            for kind, pieces in pairs(kinds) do
                local n = select(2, shapeArt(pieces):gsub(name, ""))
                T.eq(n, 6, ("%s %s at %d: %s"):format(style, kind, size, shapeArt(pieces)))
            end
        end
        local n = 0
        for _ in pairs(widths) do n = n + 1 end
        T.eq(n, 49, "each size was drawn")
        clean()
    end
end)

-- Runs f while region t's ClearAllPoints fails, as it does on a frame the client has locked.
local function locked(t, f)
    t.ClearAllPoints = function() error("locked") end
    pcall(f)
    t.ClearAllPoints = nil
end

T.test("cooldown keys: an icon whose dressing fails keeps PenUltimate UI's shape, and the fault is reported", function()
    local _, _, AB = world()
    local item, st = placed(AB, REND)
    locked(item.Cooldown:GetCountdownFontString(), function() AB.Cooldowns.Place(item) end)
    T.falsy(shapeArt(st):find("octagon"), shapeArt(st))
    T.truthy(#stub.errors > 0, "reported")
    stub.errors = {}
end)

T.test("cooldown keys: Daylight UI failing halfway through a shape leaves none of its own", function()
    local _, _, AB = world()
    local item, st = placed(AB, REND)
    locked(st.shapeHole, function() AB.Skin.ShapeCdm(st, item, st.shell, item.Icon, { st.shade }, { item.Cooldown }) end)
    T.falsy(shapeArt(st):find("octagon"), shapeArt(st))
    stub.errors = {}
end)

T.test("cooldown keys: an icon with no size yet has PenUltimate UI's shape", function()
    local _, _, AB = world()
    local item, st = placed(AB, REND)
    item:SetSize(0, 0)
    AB.Cooldowns.Place(item)
    T.falsy(shapeArt(st):find("octagon"), shapeArt(st))
    clean()
end)

-- The game can keep what it says of an item's textures secret, in a fight or out of one. Daylight UI's own wash is made later and answers.
local function secretTextures(item)
    for _, t in ipairs({ item:GetRegions() }) do
        for _, name in ipairs({ "GetObjectType", "GetDrawLayer", "GetBlendMode" }) do
            if t[name] and t ~= item.Icon then t[name] = function() return stub.Secret("OVERLAY") end end
        end
    end
end

T.test("cooldown keys: the wash of the stance you are in takes the shape while the game keeps its textures secret", function()
    local _, ns, AB = world()
    local item, st = placed(AB, REND)
    local stance, spells = 1, STANCES
    _G.GetNumShapeshiftForms = function() return #spells end
    _G.GetShapeshiftFormInfo = function(i) return 132349 + i, stance == i, true, spells[i] end
    item.cooldownInfo.overrideSpellID = STANCES[2]
    pass(AB)
    secretTextures(item)
    local add = item.CreateTexture
    local wash
    item.CreateTexture = function(...)
        wash = add(...)
        for _, name in ipairs({ "GetObjectType", "GetDrawLayer", "GetBlendMode" }) do
            wash[name] = function() return stub.Secret("OVERLAY") end
        end
        return wash
    end
    local searched, regions = 0, item.GetRegions
    item.GetRegions = function(...) searched = searched + 1; return regions(...) end

    stub.FireEvent("UPDATE_SHAPESHIFT_FORM"); stub.RunTimers()
    for _ = 1, 5 do AB.CdmEffects.Refresh(); stub.RunTimers() end
    T.falsy(AB.CdmEffects.StanceShown(item), "fixture: another stance")
    T.eq(searched, 0, "nothing is searched without a wash")

    stance = 2
    stub.FireEvent("UPDATE_SHAPESHIFT_FORM"); stub.RunTimers()
    T.truthy(AB.CdmEffects.StanceShown(item) and wash, "fixture: the stance is lit")
    for _ = 1, 5 do AB.CdmEffects.Refresh(); stub.RunTimers() end
    T.truthy(ns.CooldownKeys.Washed(item), "the wash is found")
    T.eq(wash:GetMaskTexture(1), st.shapeMask, "and cut to the shape")
    T.eq(searched, 1, "searched once")
    clean()
end)

T.test("cooldown keys: a cooldown whose shown state is secret leaves the tab as it was", function()
    local _, ns, AB = world()
    local item = placed(AB, REND)
    local told, follow = 0, ns.CooldownKeys.Follow
    ns.CooldownKeys.Follow = function(...) told = told + 1; return follow(...) end
    local shown = item.Cooldown.IsShown
    item.Cooldown.IsShown = function() return stub.Secret(true) end
    item.Cooldown:SetCooldown(1, 5)
    T.eq(told, 0, "nothing is told")
    item.Cooldown.IsShown = shown
    item.Cooldown:SetCooldown(1, 5)
    ns.CooldownKeys.Follow = follow
    T.truthy(told > 0, "told once the game says")
    clean()
end)

T.test("cooldown keys: the settings preview takes the Cooldown Manager's own look and keybinds", function()
    local DUI, ns = world()
    ns.Workspace.Open("cooldowns", "icons")
    stub.RunTimers()
    local icons = ns.WorkspaceBarPreview.Icons()
    local count, key = icons.buttons[6].Count, icons.pieces[6].key
    local function set(path, v)
        DUI:Set("ActionBars", path, v)
        stub.RunTimers()
        ns.Workspace.Preview()
    end
    set("barLooks.cdm.countColor", { 1, 0, 0 })
    local r, g, b = count:GetTextColor()
    T.truthy(r > 0.9 and g < 0.1 and b < 0.1, "its count color, over the bars'")
    set("cdmKeybinds", true)
    T.eq(key:GetAlpha(), 1, "keybinds on")
    T.eq(key:GetText(), "C-A")
    set("cdmKeybinds", false)
    T.eq(key:GetAlpha(), 0, "and off")
    T.eq(key:GetText() or "", "", "which leaves no tag")
    clean()
end)

T.test("cooldown keys: the rows of the look PenUltimate UI draws are off the page, and back without it", function()
    local DUI, ns = world()
    local page = DUI.Options.GetPage("cdm.layout")
    local function gone()
        local out = {}
        for _, group in ipairs(page.groups) do
            for _, item in ipairs(group.items) do
                if ns.Daylight.RowGone(item) then out[item.label] = true end
            end
        end
        return out
    end
    ns.HeldRows.Install()
    local off = gone()
    for _, label in ipairs({ "Button shape", "Border style", "Border thickness", "Corners", "Border color", "Custom border color", "Border glow", "Glow size" }) do
        T.truthy(off[label], label)
    end
    for _, label in ipairs({ "Icon zoom", "Stack count size", "Cooldown number color", "Button shadow" }) do T.falsy(off[label], label) end
    ns.Daylight.SetOwn("actionbars.cdm", false)
    ns.ActionBars.Apply()
    stub.RunTimers()
    T.falsy(next(gone()), "Daylight UI draws them")
    clean()
end)
