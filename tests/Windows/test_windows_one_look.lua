local stub = require("stub")
local R = require("reach")
local I = require("isolation")
local P = require("parity")

-- One shared look for every window (D18, docs/tasks/windows-one-look.yaml): the page's controls, the saved
-- values an older profile carries over, and the two previews: each control shows in one, and they touch nothing live.
-- test_parity_windows_* hold what they draw to the live windows.

local function load(saved)
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        _G.DaylightUIDB = saved and { profiles = { Default = { modules = { PinnoUI = { windows = saved } } } } } or nil
    end })
    stub.RunTimers()
    return DUI, ns
end

local function controls(ns, tab)
    ns.Workspace.Open("windows")
    ns.Workspace.SelectTab(tab)
    stub.RunTimers()
    local out, n = {}, 0
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.kind ~= "action" then
                out[c.o.label] = c
                if c.kind ~= "check" then n = n + 1 end
            end
        end
    end
    return out, n
end

T.test("one look: 89 controls at most, 93 on retail, a color in reach on every shared layer, and every setting has a control", function()
    local _, ns = load()
    local shared, n = controls(ns, 1)
    local own, m = controls(ns, 2)
    print(("    %d shared controls, %d for the quest tracker"):format(n, m))
    T.eq(n + m, ns.DUI.IS_RETAIL and 93 or 89, "controls")
    local W = ns.Style.WINDOW
    local reached = { enabled = true, dataBarBorder = true,        -- on the Data bar page (test_databar.lua)
        trackerLevels = own["Quest titles by level"] ~= nil }
    for _, w in ipairs(W.windows) do reached[w[1] .. "On"] = shared[w[2]] ~= nil end
    for _, l in ipairs(W.layers) do
        local c = shared[l[2] .. " (%)"]
        T.truthy(c and c.tint, l[2] .. " has its color and opacity in one control")
        for _, what in ipairs({ "Alpha", "Color", "Source" }) do reached[l[1] .. what] = true end
        reached[l[1] .. "Size"] = shared[(l.sizeLabel or l[2] .. " size") .. " (px)"] ~= nil
    end
    for _, l in ipairs(W.opacities) do reached[l[1] .. "Alpha"] = shared[l[2] .. " opacity (%)"] ~= nil end
    for _, l in ipairs(W.tracker) do
        reached[l[1] .. "Alpha"] = own[l[2] .. (l[7] and " (%)" or " opacity (%)")] ~= nil
        reached[l[1] .. "Color"] = l[7] and own[l[2] .. " (%)"].tint ~= nil
        reached[l[1] .. "Size"] = own[l[2] .. " size (px)"] ~= nil
    end
    reached.trackerLevels, reached.trackerTight = own["Quest titles by level"] ~= nil, own["Tighter list"] ~= nil
    reached.trackerTracked = own["Tracked quest"] ~= nil
    for key in pairs(ns.DEFAULTS.windows) do T.truthy(reached[key], key .. " has a control") end
    R.noErrors()
end)

T.test("one look: the shipped numbers", function()
    local _, ns = load()
    local d = ns.DEFAULTS.windows
    for key, want in pairs({ bodyAlpha = 0.97, sectionAlpha = 0.40, buttonEdgeAlpha = 1, hoverAlpha = 0.12, washAlpha = 0.21,
        washSize = 3, raritySize = 2, trackerBodyAlpha = ns.Style.COMIC.panelAlpha }) do
        T.near(d[key], want, 1e-9, key)
    end
    local v = ns.Style.WindowValues(function() end, "WARRIOR")
    T.near(v.tracker.body.alpha, ns.Style.COMIC.panelAlpha, 1e-9)
    T.eq(v.tracker.section, v.section, "the tracker's other pieces are the shared ones")
    T.deq(v.tracker.chip.color, ns.Style.Hex("6a9de5"), "but its tags stay blue")
    T.near(v.tracker.chip.alpha, 0.30, 1e-9)
    T.deq(v.chip.color, ns.Style.Hex("1a1d20"), "the journal's are chips")
end)

-- A profile saved with the settings of before.
local OLD = { enabled = true, schema = 4, bagsOn = false, bodyAlpha = 0.5, kitHoverAlpha = 0.3, kitButtonEdgeSize = 3,
    kitLitSource = "custom", kitLitColor = { 1, 0, 0 }, kitRaritySize = 4, raritySize = 1, edgeSize = 5, trackerBodyAlpha = 0.6,
    npcBodyAlpha = 0.9, journalZoneColor = { 1, 1, 1 }, detailsFillSize = 9, kitChipSealSize = 12, sideEdgeAlpha = 0.9,
    cardBodyAlpha = 0.2, shadowSize = 30 }

local function carried(w, what)
    T.eq(w.schema, 8, what .. ": marked")
    T.eq(w.bagsOn, false, what .. ": a window's switch")
    T.near(w.bodyAlpha, 0.5, 1e-9, what .. ": General's background")
    T.near(w.hoverAlpha, 0.3, 1e-9, what .. ": the Shared parts' hover")
    T.eq(w.buttonEdgeSize, 3, what .. ": and button border")
    T.eq(w.litSource, "custom")
    T.deq(w.litColor, { 1, 0, 0 }, what .. ": and highlight")
    T.eq(w.raritySize, 1, what .. ": General's own rarity size stays over the Shared parts'")
    T.eq(w.washSize, 5, what .. ": the selected row's edge")
    T.near(w.trackerBodyAlpha, 0.6, 1e-9, what .. ": the tracker's own background")
end

T.test("one look: an older profile carries General's and the Shared parts' values, loses the rest once, and loads without an error", function()
    local saved = {}
    for k, v in pairs(OLD) do saved[k] = v end
    local _, ns = load(saved)
    local w = ns.mod.db.windows
    carried(w, "loaded")
    for k in pairs(w) do T.truthy(k == "schema" or ns.DEFAULTS.windows[k] ~= nil, "gone: " .. k) end
    T.eq(ns.Windows.State(), "on")
    R.noErrors()

    -- A key of a later build is let be: the change runs once.

    w.kitHoverAlpha = 0.9
    ns.Windows.Migrate()
    T.near(w.hoverAlpha, 0.3, 1e-9, "not a second time")
    T.eq(w.kitHoverAlpha, 0.9)

    -- A profile built from elsewhere, and one with secrets.

    local p = { modules = { PinnoUI = { windows = {} } } }
    for k, v in pairs(OLD) do p.modules.PinnoUI.windows[k] = v end
    ns.Windows.Upgrade(p)
    carried(p.modules.PinnoUI.windows, "built")
    p.modules.PinnoUI.windows = { schema = 4, kitHoverAlpha = stub.Secret(0.3), npcBodyAlpha = stub.Secret(1) }
    ns.Windows.Upgrade(p)
    T.isnil(p.modules.PinnoUI.windows.hoverAlpha, "a secret is dropped unread")
    T.isnil(p.modules.PinnoUI.windows.npcBodyAlpha)
    R.noErrors()
end)

T.test("one look: a layer's color is the class's until one is picked; Cancel and the reset mark put it back", function()
    local _, ns = load()
    local c = controls(ns, 1)["Header rule (%)"]
    local w = ns.mod.db.windows
    local pigment = ns.Style.WindowPigment()
    T.deq(c.tint.o.get(), { pigment[1], pigment[2], pigment[3] })
    local pick
    ns.Daylight.OpenColorPicker = function(start, onChange, onClose)
        pick = { start = start, set = onChange, close = onClose }
        return true
    end
    local click = c.tint.hit:GetScript("OnClick")
    click(c.tint.hit)
    pick.set({ 0, 1, 0 })
    T.eq(w.ruleSource, "custom", "live while it is picked")
    T.deq(w.ruleColor, { 0, 1, 0 })
    pick.set(pick.start)
    pick.close()
    T.eq(w.ruleSource, "class", "Cancel")
    T.deq(w.ruleColor, ns.DEFAULTS.windows.ruleColor)
    T.falsy(c.mark:Wanted(), "nothing to reset")
    click(c.tint.hit)
    pick.set({ 0, 1, 0 })
    pick.close()
    ns.Daylight.SetOwn("windows.ruleAlpha", 0.2)
    c:Refresh()
    T.truthy(c.mark:Wanted())
    c.o.reset.run()
    T.eq(w.ruleSource, "class")
    T.near(w.ruleAlpha, ns.DEFAULTS.windows.ruleAlpha, 1e-9)

    -- A layer with a color of its own from the start.

    local e = controls(ns, 1)["Border (%)"]
    local own = ns.DEFAULTS.windows.borderColor
    T.deq(e.tint.o.get(), { own[1], own[2], own[3] })
    e.tint.hit:GetScript("OnClick")(e.tint.hit)
    pick.set({ 0, 1, 0 })
    T.deq(w.borderColor, { 0, 1, 0 })
    pick.set(pick.start)
    pick.close()
    T.eq(w.borderSource, "custom")
    T.deq(w.borderColor, own, "Cancel")
    T.falsy(e.mark:Wanted(), "nothing to reset")

    -- A color with no class behind it.

    local b = controls(ns, 1)["Background (%)"]
    b.tint.hit:GetScript("OnClick")(b.tint.hit)
    pick.set({ 1, 0, 0 })
    pick.close()
    T.deq(w.bodyColor, { 1, 0, 0 })
    T.isnil(w.bodySource)
    R.noErrors()
end)

-- == The previews ==

local function pieces(ns, id)
    return P.Pieces({ frames = { ns.WindowPreview.Sample(id).root } })
end

local function changes(ns, id, key, v)
    local before = pieces(ns, id)
    ns.Daylight.SetOwn("windows." .. key, v)
    ns.Workspace.Refresh()
    stub.RunTimers()
    local n = #P.Match(before, pieces(ns, id))
    ns.Daylight.SetOwn("windows." .. key, ns.DEFAULTS.windows[key])
    ns.Workspace.Refresh()
    stub.RunTimers()
    return n
end

T.test("one look: every shared control changes the sample window, and every tracker control the tracker's", function()
    stub.AlphaRule = true
    local util = rawget(_G, "QuestUtil")
    local ok, err = pcall(function()
        local _, ns = load()
        local W = ns.Style.WINDOW
        rawset(_G, "QuestUtil", { GetQuestIconOffer = function() return "icon" end, GetQuestIconActive = function() return "icon" end })
        for tab, at in ipairs({ { "window", W.layers }, { "tracker", W.tracker } }) do
            controls(ns, tab)
            T.truthy(ns.WindowPreview.Sample(at[1]).root:IsVisible(), at[1] .. ": drawn with the windows off")
            for _, l in ipairs(at[2]) do
                T.truthy(changes(ns, at[1], l[1] .. "Alpha", l[3] > 0.5 and 0.2 or 0.9) > 0, l[2] .. ": its opacity shows")

                -- A layer that ships at 0 shows its size and color once it has an opacity.

                if l[3] == 0 then ns.Daylight.SetOwn("windows." .. l[1] .. "Alpha", 1) end
                if l[5] then T.truthy(changes(ns, at[1], l[1] .. "Size", l[4] + 1) > 0, l[2] .. ": its size shows") end
                if l[7] then
                    T.truthy(changes(ns, at[1], l[1] .. "Color", { 0.1, 0.9, 0.1 }) > 0, l[2] .. ": its color shows")
                elseif l[6] == "accent" then
                    ns.Daylight.SetOwn("windows." .. l[1] .. "Color", { 0.1, 0.9, 0.1 })
                    ns.Workspace.Refresh()
                    T.truthy(changes(ns, at[1], l[1] .. "Source", "custom") > 0, l[2] .. ": its color shows")
                end
                ns.Daylight.SetOwn("windows." .. l[1] .. "Alpha", l[3])
            end
        end
        R.noErrors()
    end)
    stub.AlphaRule = nil
    rawset(_G, "QuestUtil", util)
    if not ok then error(err, 0) end
end)

T.test("one look: the previews make no window dressing, hear nothing and leave nothing with Daylight UI", function()
    local DUI, ns = load()
    controls(ns, 1)
    controls(ns, 2)
    T.eq(ns.Windows.State(), "off", "the windows stay off")
    T.falsy(DUI.APIReport.Painting("window"), "no paint of Daylight UI's windows")
    T.eq(ns.Windows.Pending(), 0)
    local r, h = ns.Windows.Watched()
    T.eq(r + h, 0, "no piece of Daylight UI's held")
    local roots, bad = {}, {}
    local function walk(f)
        for _, e in ipairs({ "OnEvent", "OnUpdate", "OnClick", "OnEnter", "OnMouseDown" }) do
            if f:GetScript(e) then bad[#bad + 1] = e end
        end
        T.falsy(f:IsMouseEnabled(), "takes no clicks")
        T.falsy(f:IsProtected(), "not a secure frame")
        for _, c in ipairs({ f:GetChildren() }) do
            if c.__type ~= "AnimationGroup" and c.__type ~= "Animation" then walk(c) end
        end
    end
    for _, id in ipairs({ "window", "tracker" }) do
        local root = ns.WindowPreview.Sample(id).root
        roots[root] = true
        walk(root)
    end
    T.eq(table.concat(bad, " "), "", "no script")
    local held = {}
    for path in pairs(I.Holding(roots)) do held[#held + 1] = path end
    T.eq(table.concat(held, "\n"), "", "nothing held by Daylight UI")
    R.noErrors()
end)
