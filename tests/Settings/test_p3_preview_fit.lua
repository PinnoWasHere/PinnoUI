local stub = require("stub")
local clip = require("chat_clip")
local drawn = require("drawn")

-- The Settings preview column fits its previews (docs/tasks/p3-preview-fit.yaml). Every existing
-- preview draws whole across the world at its default size: Player with its portrait and
-- status icons, Target, the Unit frames sample, the meter, Threat, the XP bar with its bloom and
-- Chat. The Player preview on "Your class" shows the player's own portrait. A window width
-- still at the old default moves to the new one; any other stays.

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
    ns.mod.db.portraits.enabled, ns.mod.db.portraits.player, ns.mod.db.portraits.target = true, true, true
    stub.RunTimers()
    for _, engine in ipairs({ "Meter", "Threat", "ChatPanel", "XPBar", "Player", "Portrait" }) do
        if ns[engine] and ns[engine].Apply then ns[engine].Apply() end
    end
    ns.Player.Target.Apply()
    stub.RunTimers()
    return DUI, ns
end

-- Every region under frame, depth first.
local function regions(frame, fn)
    for _, r in ipairs({ frame:GetRegions() }) do fn(r) end
    for _, c in ipairs({ frame:GetChildren() }) do regions(c, fn) end
end

-- The union across of every drawn region under frame, in px of the window's scale from the
-- world's left: l, r. Frames draw nothing of their own. Also the world's width.
local function across(ns, win, frame)
    local u = ns.Geometry.Px(win.p.frame, 1) * win.p.frame:GetEffectiveScale()
    local wl, wr = clip.Screen(win.specimen)
    local l, r
    regions(frame, function(g)
        if not drawn.drawn(g) then return end
        local s = drawn.masked(g, drawn.own(g))
        if not s then return end
        local gl, gr = (s.l - wl) / u, (s.r - wl) / u
        l, r = math.min(l or gl, gl), math.max(r or gr, gr)
    end)
    return l, r, (wr - wl) / u
end

-- Page, section, the preview's frame, its name, and whether it keeps the world's inset. Chat
-- fits the world by design (D14), so it only has to be inside it.
local PAGES = {
    { "player", 1, function(ns) return ns.WorkspacePlayer.Preview().Frame().frame end, "Player", true },
    { "target", 1, function(ns) return ns.WorkspacePlayer.Target.Preview().Frame().frame end, "Target", true },
    { "general", 2, function(ns) return ns.WorkspacePreview.Sample().Frame().frame end, "Unit frames", true },
    { "meters", 1, function(ns) return ns.WorkspaceMeter.Specimen().frame end, "Damage meters", true },
    { "threat", 1, function(ns) return ns.WorkspaceThreat.Specimen().frame end, "Threat", true },
    { "xp", 1, function(ns) return ns.WorkspaceXP.Specimen().frame end, "Experience bar", true },
    { "chat", 1, function(ns) return ns.WorkspaceChat.Specimen().frame end, "Chat", false },
}

-- The UI scales whose px per UI unit is at most the settings scale's 1.2, where unit frames draw
-- at their reference size or smaller. Above it a unit frame is wider in px and is drawn smaller
-- (D15, test_p3_preview_scale).
for _, sc in ipairs({ { 5120, 1440, 0.64 }, { 5120, 1440, 0.5333 } }) do
    T.test(("preview fit: every default preview draws whole across the world at UI scale %s"):format(sc[3]), function()
        local _, ns = load(sc)
        T.truthy(ns.Layout.PxPerUnit() <= 1.2 + 1e-9, "at most the settings scale's px per unit")
        T.eq(ns.Workspace.FRAME.preview, 507, "the widest default preview, its inset and the column's padding")
        for _, page in ipairs(PAGES) do
            drawn.measured(function()
                ns.Workspace.Open(page[1])
                ns.Workspace.SelectTab(page[2])
                stub.RunTimers()     -- it is measured a frame later
            end)
            local win = ns.Workspace.Window()
            local s = ns.Layout.Scale(win.p.frame)
            local inset = page[5] and ns.Layout.Px(ns.WorkspacePreview.COLUMN.inset, s) or 0
            local l, r, w = across(ns, win, page[3](ns))
            T.truthy(l and r, page[4] .. ": something drawn")
            local msg = ("%s: %.1f to %.1f in a %.1f px world, inset %d"):format(page[4], l, r, w, inset)
            T.truthy(l >= inset - 0.5 and r <= w - inset + 0.5, msg)
            ns.Workspace.Close()
        end
    end)
end

-- The preview's portrait art file, or nil.
local function portraitFile(frame)
    local file
    regions(frame, function(g)
        local t = g.GetTexture and g:GetTexture()
        if drawn.drawn(g) and type(t) == "string" and t:find("\\Portrait", 1, true) then file = t end
    end)
    return file
end

T.test("preview fit: Your class shows the player's own portrait, a picked class its own, the Target its fixture's", function()
    local _, ns = load()
    local WPv = ns.WorkspacePreview
    ns.Workspace.Open("player")
    local frame = ns.WorkspacePlayer.Preview().Frame().frame
    T.eq(WPv.Class(), WPv.OWN, "Your class by default")
    local live = portraitFile(ns.Player.Frame().frame)
    T.truthy(live and live:find("DRUID", 1, true), "the live frame draws the player's class: " .. tostring(live))
    T.eq(portraitFile(frame), live, "the preview draws the live frame's portrait")

    WPv.SetClass("MAGE")
    ns.Workspace.Preview()
    T.truthy((portraitFile(frame) or ""):find("MAGE", 1, true), "a picked class: its portrait")
    WPv.SetClass(WPv.OWN)
    ns.Workspace.Preview()
    T.eq(portraitFile(frame), live, "back on Your class: the player's own again")
    ns.Workspace.Close()

    ns.Workspace.Open("target")
    local t = portraitFile(ns.WorkspacePlayer.Target.Preview().Frame().frame)
    T.truthy(t and t:find("MAGE", 1, true), "the Target keeps its fixture's portrait: " .. tostring(t))
    ns.Workspace.Close()
end)

T.test("preview fit: a stored width at the old default moves to the new one; a width the player set stays", function()
    for _, case in ipairs({ { 1248, nil }, { 1400, 1400 } }) do
        local _, ns = load()
        local W, L = ns.Workspace, ns.Layout
        T.eq(W.DEFAULTS.w, 1289, "the old default plus the column's 41 px")
        local s = L.Store(W.KEY)
        s.w, s.schema = case[1], 11
        W.Open("player")
        T.eq(rawget(s, "w"), case[2], "stored " .. case[1])
        T.eq(s.schema, L.SCHEMA)
        W.Close()
    end
end)
