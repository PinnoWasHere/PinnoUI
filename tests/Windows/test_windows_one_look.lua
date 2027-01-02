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
        _G.DaylightUIDB = saved and { profiles = { Default = { modules = { PenUltimateUI = { windows = saved } } } } } or nil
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

T.test("one look: the page has its switches, one opacity and the quest tracker's rows, and every setting has a control", function()
    local _, ns = load()
    local shared, n = controls(ns, 1)
    local own = controls(ns, 2)
    T.eq(n, 1, "one opacity, no color, size or border")
    local W = ns.Style.WINDOW
    local reached = { enabled = true, dataBarBorder = true,        -- on the Data bar page (test_databar.lua)
        bodyAlpha = shared["Window opacity (%)"] ~= nil }
    for _, s in ipairs(W.switches) do reached[s[1] .. "On"] = shared[s[2]] ~= nil end
    for _, l in ipairs(W.tracker) do
        reached[l[1] .. "Alpha"] = own[l[2] .. (l[7] and " (%)" or " opacity (%)")] ~= nil
        reached[l[1] .. "Color"] = l[7] and own[l[2] .. " (%)"].tint ~= nil
        reached[l[1] .. "Size"] = own[l[2] .. " size (px)"] ~= nil
    end
    reached.trackerLevels, reached.trackerTight = own["Quest titles by level"] ~= nil, own["Tighter list"] ~= nil
    reached.trackerTracked = own["Tracked quest"] ~= nil
    for key in pairs(ns.DEFAULTS.windows) do
        T.truthy(reached[key] or key ~= "bodyAlpha" and ns.Links.Of("windows", key), key .. " has a control here or on Global appearance")
    end
    R.noErrors()
end)

T.test("one look: the words beside the sample window say the windows are off only while they are", function()
    local _, ns = load()
    ns.Workspace.Open("windows")
    stub.RunTimers()
    local note, switch = ns.Workspace.Window().inputs.note, ns.Workspace.Window().switch
    switch.o.set(false)
    stub.RunTimers()
    T.eq(note:GetText(), "Off: changes apply when you turn it on.")
    switch.o.set(true)
    stub.RunTimers()
    T.eq(note:GetText(), "A sample window. Its colors and borders are set in Global appearance.")
end)

T.test("one look: the shipped numbers", function()
    local _, ns = load()
    local v = ns.Style.WindowValues(function() end, "WARRIOR")
    for key, want in pairs({ body = 0.97, section = 0.40, buttonEdge = 1, hover = 0.12, wash = 0.21 }) do T.near(v[key].alpha, want, 1e-9, key) end
    T.eq(v.edge.size, 3, "the selected row's edge")
    T.eq(v.rarity.size, 2)
    T.near(v.tracker.body.alpha, ns.Style.COMIC.panelAlpha, 1e-9)
    T.eq(v.tracker.section, v.section, "the tracker's other pieces are the shared ones")
    T.deq(v.tracker.chip.color, ns.Style.Hex("6a9de5"), "but its tags stay blue")
    T.near(v.tracker.chip.alpha, 0.30, 1e-9)
    T.deq(v.chip.color, ns.Style.Hex("1a1d20"), "the journal's are chips")
end)

-- A profile saved with the settings of before.
local OLD = { enabled = true, schema = 8, bagsOn = false, bankOn = true, npcOn = false, bodyAlpha = 0.5, hoverAlpha = 0.3, buttonEdgeSize = 3,
    litSource = "custom", litColor = { 1, 0, 0 }, raritySize = 1, borderColor = { 0, 1, 0 }, kitLitSource = "custom", trackerBodyAlpha = 0.6,
    trackerTagColor = { 1, 0, 0 } }

local function carried(w, what)
    T.eq(w.schema, 9, what .. ": marked")
    T.eq(w.bagsOn, false, what .. ": a big window's switch")
    T.near(w.bodyAlpha, 0.5, 1e-9, what .. ": the opacity")
    T.near(w.trackerBodyAlpha, 0.6, 1e-9, what .. ": the tracker's own background")
    T.deq(w.trackerTagColor, { 1, 0, 0 }, what .. ": and its tags' color")
    for _, k in ipairs({ "bankOn", "npcOn", "hoverAlpha", "buttonEdgeSize", "litSource", "litColor", "raritySize", "kitLitSource" }) do
        T.isnil(rawget(w, k), what .. ": gone: " .. k)
    end
    T.truthy(w.borderColor == nil or w.borderColor[2] ~= 1, what .. ": the border is Global appearance's")
end

T.test("one look: an older profile keeps its switches, opacity and tracker, loses every other look, and loads without an error", function()
    local function old()
        local t = {}
        for k, v in pairs(OLD) do t[k] = v end
        return t
    end
    local _, ns = load(old())
    carried(ns.mod.db.windows, "loaded")
    T.eq(ns.Windows.State(), "on")
    R.noErrors()

    -- A profile built from elsewhere, and one with secrets.

    local p = { modules = { PenUltimateUI = { windows = old() } } }
    ns.Windows.Upgrade(p)
    carried(p.modules.PenUltimateUI.windows, "built")
    p.modules.PenUltimateUI.windows = { schema = 4, hoverAlpha = stub.Secret(0.3), litColor = { stub.Secret(1), 0, 0 } }
    ns.Windows.Upgrade(p)
    T.isnil(p.modules.PenUltimateUI.windows.hoverAlpha, "a secret is dropped unread")
    T.isnil(p.modules.PenUltimateUI.windows.litColor)
    R.noErrors()
end)

T.test("one look: Cancel and the reset mark put a tracker layer's color back", function()
    local _, ns = load()
    local c = controls(ns, 2)["Tag background (%)"]
    local w, own = ns.mod.db.windows, ns.DEFAULTS.windows.trackerTagColor
    T.deq(c.tint.o.get(), own)
    local pick
    ns.Daylight.OpenColorPicker = function(start, onChange, onClose)
        pick = { start = start, set = onChange, close = onClose }
        return true
    end
    local click = c.tint.hit:GetScript("OnClick")
    click(c.tint.hit)
    pick.set({ 0, 1, 0 })
    T.deq(w.trackerTagColor, { 0, 1, 0 }, "live while it is picked")
    pick.set(pick.start)
    pick.close()
    T.deq(w.trackerTagColor, own, "Cancel")
    T.falsy(c.mark:Wanted(), "nothing to reset")
    click(c.tint.hit)
    pick.set({ 0, 1, 0 })
    pick.close()
    ns.Daylight.SetOwn("windows.trackerTagAlpha", 0.2)
    c:Refresh()
    T.truthy(c.mark:Wanted())
    c.o.reset.run()
    T.deq(w.trackerTagColor, own)
    T.near(w.trackerTagAlpha, ns.DEFAULTS.windows.trackerTagAlpha, 1e-9)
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

T.test("one look: the opacity and Global appearance's look change the sample window, and every tracker control the tracker's", function()
    stub.AlphaRule = true
    local util = rawget(_G, "QuestUtil")
    local ok, err = pcall(function()
        local _, ns = load()
        local W = ns.Style.WINDOW
        rawset(_G, "QuestUtil", { GetQuestIconOffer = function() return "icon" end, GetQuestIconActive = function() return "icon" end })
        controls(ns, 1)
        T.truthy(ns.WindowPreview.Sample("window").root:IsVisible(), "window: drawn with the windows off")
        for key, v in pairs({ bodyAlpha = 0.2, bodyColor = { 0.1, 0.9, 0.1 }, borderColor = { 0.1, 0.9, 0.1 }, borderSize = 6 }) do
            T.truthy(changes(ns, "window", key, v) > 0, key .. " shows")
        end
        controls(ns, 2)
        T.truthy(ns.WindowPreview.Sample("tracker").root:IsVisible(), "tracker: drawn with the windows off")
        for _, l in ipairs(W.tracker) do
            T.truthy(changes(ns, "tracker", l[1] .. "Alpha", l[3] > 0.5 and 0.2 or 0.9) > 0, l[2] .. ": its opacity shows")

            -- A layer that ships at 0 shows its size and color once it has an opacity.

            if l[3] == 0 then ns.Daylight.SetOwn("windows." .. l[1] .. "Alpha", 1) end
            if l[5] then T.truthy(changes(ns, "tracker", l[1] .. "Size", l[4] + 2) > 0, l[2] .. ": its size shows") end
            if l[7] then T.truthy(changes(ns, "tracker", l[1] .. "Color", { 0.1, 0.9, 0.1 }) > 0, l[2] .. ": its color shows") end
            ns.Daylight.SetOwn("windows." .. l[1] .. "Alpha", l[3])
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
