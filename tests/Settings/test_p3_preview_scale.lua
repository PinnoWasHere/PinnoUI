local stub = require("stub")
local clip = require("chat_clip")
local drawn = require("drawn")

-- Settings previews scale down to fit the world (docs/tasks/p3-preview-scale.yaml, D15). A
-- preview whose drawn extent passes the world less its inset is shown smaller, whole and
-- centered. It lays out again at the smaller scale, so its edges stay on whole px; the Player
-- and the Target lay out at their live frame's scale and are drawn smaller as a whole (D17).
-- The live frames keep their set size (D14) and nothing is stored.
--
-- A page far smaller than Target's own box grows past 1 up to Workspace.PREVIEW_CEIL instead of
-- sitting tiny in it (owner, 2026-12-31): the Target page itself, named below.

local function player()
    return { name = "Pinno", class = "DRUID", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, mana = 300,
        maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

local function load(sc)
    sc = sc or { 5120, 1440, 0.64 }
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player() })
        stub.SetScreen(sc[1], sc[2], sc[3])
    end })
    stub.FireEvent("PLAYER_LOGIN")
    DUI:Set("InfoPanel", "meter.enabled", true)
    DUI:Set("InfoPanel", "threat.enabled", true)
    ns.mod.db.player.enabled = true
    ns.mod.db.target = ns.mod.db.target or {}
    ns.mod.db.target.enabled = true
    ns.mod.db.portraits.enabled = true
    stub.RunTimers()
    for _, engine in ipairs({ "Meter", "Threat", "ChatPanel", "XPBar", "Player", "Portrait" }) do
        if ns[engine] and ns[engine].Apply then ns[engine].Apply() end
    end
    ns.Player.Target.Apply()
    stub.RunTimers()
    return DUI, ns
end

local measured = drawn.measured

local function regions(frame, fn)
    for _, r in ipairs({ frame:GetRegions() }) do fn(r) end
    for _, c in ipairs({ frame:GetChildren() }) do regions(c, fn) end
end

-- The rect of region g the client draws: cut to the frames that clip it, and to the masks that hide all outside them.
local function seen(g) return drawn.masked(g, drawn.rect(g)) end

-- What frame draws in px from the world's top left (y down): l, r, t, b, and the world's size.
-- Also every drawn texture's edges in screen px, for the whole px check: the unit frames snap
-- to the screen's grid (Player gridOrigin).
local function extent(ns, win, frame)
    local u = ns.Geometry.Px(win.p.frame, 1) * win.p.frame:GetEffectiveScale()
    local wl, wr, wt, wb = clip.Screen(win.specimen)
    local l, r, t, b
    local edges = {}
    regions(frame, function(g)
        if not drawn.drawn(g) then return end
        local s, whole = seen(g), drawn.own(g)
        if not s then return end
        local gl, gr, gt, gb = (s.l - wl) / u, (s.r - wl) / u, (wt - s.t) / u, (wt - s.b) / u
        l, r = math.min(l or gl, gl), math.max(r or gr, gr)
        t, b = math.min(t or gt, gt), math.max(b or gb, gb)
        if g:GetObjectType() == "Texture" then edges[#edges + 1] = { whole.l / u, whole.r / u, whole.t / u, whole.b / u, tex = g } end
    end)
    return { l = l, r = r, t = t, b = b, w = (wr - wl) / u, h = (wt - wb) / u, edges = edges }
end

local function fits(ns, win, e, name, axes)
    local inset = ns.Layout.Px(ns.WorkspacePreview.COLUMN.inset, ns.Layout.Scale(win.p.frame))
    local msg = ("%s: %.1f to %.1f across, %.1f to %.1f down, in a %.1f x %.1f world, inset %d"):format(name, e.l, e.r,
        e.t, e.b, e.w, e.h, inset)
    T.truthy(e.l >= inset - 0.5 and e.r <= e.w - inset + 0.5, msg)
    if axes ~= "x" then T.truthy(e.t >= inset - 0.5 and e.b <= e.h - inset + 0.5, msg) end
    -- Centered: the room each side differs by at most a px.
    T.truthy(math.abs(e.l - (e.w - e.r)) <= 1.01, name .. ": centered across, " .. msg)
end

-- The textures of e drawn on whole screen px, as a set. Soft art (a bloom's
-- rotated corners) sits between px at any scale and is left out.
local function onGrid(e)
    local set = {}
    for _, g in ipairs(e.edges) do
        local ok = true
        for i = 1, 4 do
            local v = g[i]
            if math.abs(v - math.floor(v + 0.5)) > 1e-3 then ok = false end
        end
        if ok then set[g.tex] = true end
    end
    return set
end

-- Every texture on whole px in base is still on whole px in e (scaled), and there are some.
local function whole(e, base, name)
    local now, kept, off = onGrid(e), 0, 0
    for _, g in ipairs(e.edges) do
        if base[g.tex] then
            if now[g.tex] then kept = kept + 1 else off = off + 1 end
        end
    end
    T.truthy(kept > 10, name .. ": textures on whole px at both scales: " .. kept)
    T.eq(off, 0, name .. ": textures moved off whole px by the scale")
end

-- Opens page id (tab when given), then lets the client draw it: the fit measures what the
-- preview draws on the next frame.
local function open(ns, id, tab)
    ns.Workspace.Open(id)
    if tab then ns.Workspace.SelectTab(tab) end
    stub.RunTimers()
    return ns.Workspace.Window()
end

T.test("preview scale: a 900 px XP bar fits the world whole, smaller, on whole px", function()
    local _, ns = load()
    measured(function()
        T.truthy(ns.XPBar.Set("look", "current"))  -- its texts stand over the bar; the comic look's stand past its ends
        T.truthy(ns.XPBar.Set("ticks", true))      -- the look ships them off
        T.truthy(ns.XPBar.Set("w", 440))
        local win = open(ns, "xp")
        T.eq(win.specimen:GetScale(), 1, "440 at 1")
        local base = onGrid(extent(ns, win, ns.WorkspaceXP.Specimen().frame))
        ns.Workspace.Close()
        T.truthy(ns.XPBar.Set("w", 900))
        win = open(ns, "xp")
        local f = win.specimen:GetScale()
        T.truthy(f < 1, "drawn smaller: " .. f)
        local e = extent(ns, win, ns.WorkspaceXP.Specimen().frame)
        fits(ns, win, e, "XP 900")
        whole(e, base, "XP 900")
        T.eq(ns.XPBar.Settings().w, 900, "the stored width stays")
        ns.Workspace.Close()
    end)
end)

T.test("preview scale: the Player at 1080p, UI scale 1 fits whole, smaller, laid out as the live one", function()
    local _, ns = load({ 1920, 1080, 1 })
    measured(function()
        local w, h = ns.Player.Settings().w, ns.Player.Settings().h
        T.truthy(ns.Player.Set("eyes.on", false))
        T.truthy(ns.Player.Set("auras.look", "quiet"))      -- its icons hang no tag
        T.truthy(ns.Player.Set("w", w * 0.8))
        T.truthy(ns.Player.Set("h", h * 0.8))
        for _, kind in ipairs({ "buff", "debuff" }) do T.truthy(ns.Player.Set("auras." .. kind .. "Size", 17)) end
        local win = open(ns, "player")
        T.eq(win.specimen:GetScale(), 1, "a smaller Player at 1")
        ns.Workspace.Close()
        T.truthy(ns.Player.Set("w", w))
        T.truthy(ns.Player.Set("h", h))
        for kind, size in pairs({ buff = 22, debuff = 30 }) do T.truthy(ns.Player.Set("auras." .. kind .. "Size", size)) end
        T.truthy(ns.Player.Set("eyes.on", true))
        T.truthy(ns.Player.Set("auras.look", "paper"))
        win = open(ns, "player")
        local f = win.specimen:GetScale()
        T.truthy(f < 1, "drawn smaller: " .. f)
        local live, preview = ns.Player.Frame(), ns.WorkspacePlayer.Preview().Frame()
        local e = extent(ns, win, preview.frame)
        fits(ns, win, e, "Player at 1080p")
        local function width(fr) local l, r = clip.Screen(fr); return r - l end
        T.near(width(preview.health), width(live.health) * f, 1e-6, "the preview's body f times the live one's")
        ns.Workspace.Close()
    end)
end)

T.test("preview scale: an open eye panel with tagged aura icons fits whole, smaller; every other default preview stays at scale 1 at 1440, UI scale 0.64", function()
    local _, ns = load()
    measured(function()
        for page, P in pairs({ player = ns.Player, target = ns.Player.Target }) do
            local shown = open(ns, page)
            T.truthy(shown.specimen:GetScale() < 1, page .. ": drawn smaller, " .. shown.specimen:GetScale())
            local p = page == "player" and ns.WorkspacePlayer.Preview() or ns.WorkspacePlayer.Target.Preview()
            fits(ns, shown, extent(ns, shown, p.Frame().frame), page .. " with its eye panel")
            ns.Workspace.Close()
            T.truthy(P.Set("eyes.on", false))
            T.truthy(P.Set("auras.look", "quiet"))
        end
        T.truthy(open(ns, "general", 2).specimen:GetScale() < 1, "the shared look's Player keeps its eye panel: drawn smaller")
        ns.Workspace.Close()
        for _, page in ipairs({ { "player" }, { "target" }, { "meters" }, { "threat" },
            { "chat" }, { "general", 1 } }) do
            local win = open(ns, page[1], page[2])
            local label = page[1] .. " " .. (page[2] or 1)
            T.eq(win.specimen:GetScale(), 1, label .. ": scale 1")
            ns.Workspace.Close()
        end
        local win = open(ns, "xp")
        T.eq(win.specimen:GetScale(), 1, "the comic bar with its texts past its ends: scale 1")
        fits(ns, win, extent(ns, win, ns.WorkspaceXP.Specimen().frame), "XP default")
        ns.Workspace.Close()
        T.truthy(ns.XPBar.Set("look", "current"))
        T.truthy(ns.XPBar.Set("w", 440))
        win = open(ns, "xp")
        T.eq(win.specimen:GetScale(), 1, "the former look at 440: scale 1")
        fits(ns, win, extent(ns, win, ns.WorkspaceXP.Specimen().frame), "XP in the former look")
        ns.Workspace.Close()
    end)
end)

T.test("preview scale: the meter at 900 and Threat at 800 fit across, smaller; the live windows keep their width", function()
    local _, ns = load()
    measured(function()
        for _, c in ipairs({ { "meters", function(k, v) ns.Meter.Set("main", k, v) end, 900, function() return ns.WorkspaceMeter.Specimen().frame end },
            { "threat", ns.Threat.Set, 800, function() return ns.WorkspaceThreat.Specimen().frame end } }) do
            c[2]("w", c[3])
            local win = open(ns, c[1])
            T.truthy(win.specimen:GetScale() < 1, c[1] .. ": drawn smaller")
            local e = extent(ns, win, c[4]())
            fits(ns, win, e, c[1] .. " at " .. c[3], "x")
            ns.Workspace.Close()
        end
    end)
end)

T.test("preview scale: a held size change refits with the last measure; back at 440, the commit draws at 1", function()
    local _, ns = load()
    T.truthy(ns.XPBar.Set("look", "current"))
    T.truthy(ns.XPBar.Set("w", 440))
    measured(function()
        local win = open(ns, "xp")
        T.eq(win.specimen:GetScale(), 1, "440 fits")
        T.truthy(ns.XPBar.Set("w", 900))
        ns.Workspace.Preview()
        T.truthy(win.specimen:GetScale() < 1, "900 is drawn smaller")
        fits(ns, win, extent(ns, win, ns.WorkspaceXP.Specimen().frame), "XP 900 held")
        T.truthy(ns.XPBar.Set("w", 440))
        ns.Workspace.Preview()
        fits(ns, win, extent(ns, win, ns.WorkspaceXP.Specimen().frame), "XP 440 held")
        ns.Workspace.Refresh()
        stub.RunTimers()
        T.eq(win.specimen:GetScale(), 1, "440 at 1 again once committed")
        ns.Workspace.Close()
    end)
end)

T.test("preview scale: a scaled page leaves the next page at its own scale; the world keeps its place", function()
    local _, ns = load()
    T.truthy(ns.XPBar.Set("w", 900))
    measured(function()
        local win = open(ns, "xp")
        local wl, wr, wt, wb = clip.Screen(win.specimen)
        T.truthy(win.specimen:GetScale() < 1, "XP at 900 smaller")
        ns.Workspace.Open("chat")
        stub.RunTimers()
        T.eq(win.specimen:GetScale(), 1, "Chat at 1")
        local l, r, t, b = clip.Screen(win.specimen)
        T.near(l, wl, 1e-6)
        T.near(r, wr, 1e-6)
        T.near(t, wt, 1e-6)
        T.near(b, wb, 1e-6)
        ns.Workspace.Close()
    end)
end)
