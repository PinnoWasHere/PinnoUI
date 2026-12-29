local stub = require("stub")
local R = require("reach")
local BW = require("bagworld")
require("former_look").Use()

-- Codex review 2 of p3-window-reach (docs/tasks/p3-window-reach-review2.md), finding 1: a profile saved
-- by an older version, imported into the one in use, takes the windows it was saved with.

local function copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = copy(x) end
    return t
end

local function logout()
    stub.FireEvent("PLAYER_LOGOUT")
    return copy(_G.DaylightUIDB)
end

-- The game's profile encoder, faked as Daylight UI's own tests fake it (test_profiles.lua): a
-- store behind a token, so a round trip returns an equal table.
local function fakeEncoding()
    local store, n = {}, 0
    _G.C_EncodingUtil = {
        SerializeCBOR = function(v) n = n + 1; store[n] = copy(v); return "cbor" .. n end,
        DeserializeCBOR = function(s) return copy(store[tonumber(s:match("^cbor(%d+)$"))]) end,
        CompressString = function(s) return "z" .. s end,
        DecompressString = function(s) return s:sub(2) end,
        EncodeBase64 = function(s) return "b" .. s end,
        DecodeBase64 = function(s) return s:sub(2) end,
    }
end

local function loadSaved(saved)
    return R.load(function()
        BW.world()()
        fakeEncoding()
        _G.DaylightUIDB = saved
    end, { bags = true })
end

local function openBags()
    BW.OpenBags()
    T.truthy(DaylightUIBag:IsShown(), "fixture: the bags open")
    return DaylightUIBag
end

local function closeBags()
    DaylightUIBag:Hide()
    stub.RunTimers()
end

-- A profile's text as a build before the per-window switches shared it: the windows on or off,
-- the background at 34%, no window switch and no schema mark.
local function oldText(DUI, ns, on)
    R.set(ns, "enabled", on)
    R.set(ns, "bodyAlpha", 0.34)
    local P = DUI.Profiles
    local snap = P.Snapshot()
    local w = snap.modules.PinnoUI.windows
    T.truthy(type(w) == "table", "fixture: the shared windows settings")
    w.schema = nil
    for _, win in ipairs(ns.Style.WINDOW.windows) do w[win[1] .. "On"] = nil end
    w.enabled = on or nil
    return P.Encode(snap)
end

-- A shared profile carrying one Chat setting and nothing of PinnoUI's.
local function chatText(DUI)
    local P = DUI.Profiles
    local snap = P.Snapshot()
    return P.Encode({ v = snap.v, screen = snap.screen, general = {}, positions = {},
        modules = { Chat = { fontSize = 15 } } })
end

-- Daylight UI's import box, into the profile in use with every part, then Later on its reload.
local function importLater(DUI, text)
    stub.Dismiss()
    DUI.Profiles.ShowImport()
    local box = _G.DaylightUIProfileBox
    box.edit:SetText(text)
    box.mode.into:GetScript("OnClick")()
    T.truthy(box.mode.into.on, "fixture: into the profile in use")
    box.go:GetScript("OnClick")()
    T.falsy(box:IsShown(), "fixture: imported: " .. tostring(box.status.__text))
    if not stub.Asked() and DUI.Installer and DUI.Installer.Done then DUI.Installer.Done() end
    T.eq(stub.Asked(), "profileReload", "fixture: asked to reload")
    stub.Answer(false)
    stub.RunTimers()
end

-- The Windows page's own switch, clicked as the player clicks it.
local function clickSwitch(ns)
    ns.Workspace.Open("windows")
    local c = ns.Workspace.Window().switch
    if not c then error("no PinnoUI windows switch in the header") end
    c.hit:GetScript("OnClick")(c.hit)
    stub.RunTimers()
end

local function switches(ns)
    local out = {}
    for _, win in ipairs(ns.Style.WINDOW.windows) do out[win[1]] = ns.mod.db.windows[win[1] .. "On"] end
    return out
end

local function characterOnly(ns, what)
    for id, v in pairs(switches(ns)) do T.eq(v, id == "character" or id == "other", what .. ": " .. id .. "'s switch") end
end

local function everyWindow(ns, what)
    for id, v in pairs(switches(ns)) do T.eq(v, true, what .. ": " .. id .. "'s switch") end
end

-- Imported on: the Character window alone after the reload.

T.test("windows reach review 2: an old profile imported on keeps the Character window alone", function()
    local DUI, ns = loadSaved(nil)
    local text = oldText(DUI, ns, true)
    R.set(ns, "enabled", false)
    importLater(DUI, text)
    local DUI2, ns2 = loadSaved(logout())
    T.eq(ns2.mod.db.windows.enabled, true, "fixture: the import brought the windows on")
    T.eq(ns2.mod.db.windows.schema, ns2.Windows.SCHEMA, "the mark is kept")
    characterOnly(ns2, "after the reload")
    R.native(DUI2, ns2, openBags(), "the bags stay Daylight UI's after the reload")
    T.near(R.dressedOnShow(DUI2, ns2, DaylightUICharacter, "character"), 0.34, 1e-6,
        "the Character window in the imported background")
    R.noErrors()
end)

-- Imported off: every window once the player turns the windows on.

T.test("windows reach review 2: an old profile imported off takes every window when turned on", function()
    local DUI, ns = loadSaved(nil)
    local text = oldText(DUI, ns, false)
    R.set(ns, "enabled", true)
    importLater(DUI, text)
    local DUI2, ns2 = loadSaved(logout())
    T.eq(ns2.mod.db.windows.enabled, false, "fixture: the import brought the windows off")
    clickSwitch(ns2)
    everyWindow(ns2, "turned on after the reload")
    R.dressedAs(DUI2, ns2, openBags(), { body = 0.34, rule = 0.40, shadow = 0.26, shadowSize = 16 },
        "the bags dressed after the reload")
    R.noErrors()
end)

-- A shared profile with no PinnoUI settings is a fresh one for the windows.

T.test("windows reach review 2: a profile imported with only a Chat setting takes every window when turned on", function()
    local DUI = loadSaved(nil)
    importLater(DUI, chatText(DUI))
    local _, ns2 = loadSaved(logout())
    clickSwitch(ns2)
    T.eq(ns2.mod.db.windows.enabled, true, "fixture: on")
    everyWindow(ns2, "turned on after the reload")
    R.noErrors()
end)

-- A new profile copied from an old one is read as the old one was saved.

T.test("windows reach review 2: a new profile made from an old one's text is read as it was shared", function()
    local DUI, ns = loadSaved(nil)
    local text = oldText(DUI, ns, true)
    local P = DUI.Profiles
    local name = P.Create("Shared", (P.Decode(text)))
    T.truthy(name, "fixture: created")
    local w = DaylightUIDB.profileData[name].modules.PinnoUI.windows
    T.eq(w.schema, ns.Windows.SCHEMA, "marked as it is made")
    for _, win in ipairs(ns.Style.WINDOW.windows) do
        T.eq(w[win[1] .. "On"], win[1] == "character" or win[1] == "other", win[1] .. "'s switch")
    end
    R.noErrors()
end)

-- Finding 6. The Windows page and its tracker tab on secret settings: every real control shows its
-- default and no reset mark, with no error.

local NW = require("npcworld")

-- Every control on the open tab, by label.
local function controls(ns)
    local out = {}
    local sw = ns.Workspace.Window().switch
    if sw then out[sw.o.label] = sw end
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            local label = c and c.o and c.o.label
            if type(label) == "function" then label = label() end
            if label then out[label] = c end
        end
    end
    return out
end

local function openTab(ns, i)
    ns.Workspace.Open("windows")
    ns.Workspace.SelectTab(i)
    ns.Workspace.Refresh()
    stub.RunTimers()
    return controls(ns)
end

local function checkPlain(ns, list, what)
    local d = ns.DEFAULTS.windows
    for label, key in pairs(list) do
        local c = what[label]
        T.truthy(c, "fixture: the control " .. label)
        local v = c.o.get()
        T.falsy(issecretvalue(v), label .. " hands on no secret")
        local want = d[key]
        if type(want) == "table" then
            T.deq(v, { want[1], want[2], want[3] }, label .. " shows its default")
        elseif type(want) == "number" then
            T.near(v, label:find("%(%%%)") and want * 100 or want, 1e-9, label .. " shows its default")
        else
            T.eq(v, want, label .. " shows its default")
        end
        if c.mark then T.falsy(c.mark:Wanted() or c.mark.frame:IsShown(), label .. " shows no reset mark") end
    end
end

T.test("windows reach review 2: the Windows page and its tracker tab read secret settings as their defaults", function()
    stub.pluginLoaded = nil        -- the page beside the shipped look
    local _, ns = R.load(NW.world({}))
    R.set(ns, "enabled", true)
    local w = ns.mod.db.windows
    w.enabled = stub.Secret(true)
    w.bagsOn = stub.Secret(false)
    w.bodyAlpha = stub.Secret(0.3)
    w.borderColor = { 0.1, stub.Secret(0.2), 0.3 }
    w.borderSize = stub.Secret(3)
    w.ruleSource = stub.Secret("custom")
    w.trackerBodyAlpha = stub.Secret(0.5)
    w.trackerRuleSize = stub.Secret(5)

    local page = openTab(ns, 1)
    checkPlain(ns, {
        ["PinnoUI windows"] = "enabled", ["Bags"] = "bagsOn", ["Background (%)"] = "bodyAlpha",
        ["Border (%)"] = "borderAlpha", ["Border size (px)"] = "borderSize", ["Header rule (%)"] = "ruleAlpha",
    }, page)
    local pigment = ns.Style.WindowPigment()
    T.deq(page["Header rule (%)"].tint.o.get(), { pigment[1], pigment[2], pigment[3] }, "Header rule (%) shows the class color")
    T.eq(ns.DEFAULTS.windows.borderSource, "custom", "fixture: the border has its own color")
    T.deq(page["Border (%)"].tint.o.get(), ns.DEFAULTS.windows.borderColor, "Border (%) shows its default color")
    w.bodyColor = { 0.1, stub.Secret(0.2), 0.3 }
    T.deq(page["Background (%)"].tint.o.get(), ns.DEFAULTS.windows.bodyColor, "a secret channel reads as the default color")
    R.noErrors()

    checkPlain(ns, {
        ["Background opacity (%)"] = "trackerBodyAlpha", ["Header rule size (px)"] = "trackerRuleSize",
    }, openTab(ns, 2))
    R.noErrors()

    -- A plain value off its default still shows the mark.

    w.trackerBodyAlpha = 0.5
    local own = openTab(ns, 2)
    T.near(own["Background opacity (%)"].o.get(), 50, 1e-9, "the plain value shows")
    T.truthy(own["Background opacity (%)"].mark:Wanted(), "with its reset mark")
    R.noErrors()
end)

-- Finding 4. A later painter claims nothing and paints the Character window's header rule at 71%.
-- A setting that does not reach the Character window's header leaves that rule as the painter
-- left it, closed or open.

local CW = require("charworld")

T.test("windows reach review 2: a setting that does not reach the Character window's header leaves a later painter's rule", function()
    local world = CW.world({ items = { Head = CW.item("Crown", { quality = 3 }) } })
    local DUI, ns = R.load(world)
    R.set(ns, "enabled", true)
    local f = DaylightUICharacter
    local calls = 0
    DUI.API.For("Peer").Paint("window", function(w, parts)
        calls = calls + 1
        if w == f and type(parts.rule) == "table" then parts.rule:SetVertexColor(0.9, 0.8, 0.7, 0.71) end
    end)
    ToggleCharacter("PaperDollFrame")
    DUI.Char.Follow.Tick()
    stub.RunTimers()
    T.near(R.vc(f.rule)[4], 0.71, 1e-6, "fixture: the later painter's rule on the opened window")
    f:Hide()
    stub.RunTimers()
    local before = calls
    for _, case in ipairs({ { "bodyAlpha", 0.5 }, { "trackerRuleAlpha", 0.2 }, { "borderSize", 3 },
        { "shadowAlpha", 0.1 }, { "headerAlpha", 0.2 },
        { "tabAlpha", 0.5 }, { "sectionAlpha", 0.3 }, { "hoverAlpha", 0.3 } }) do
        R.set(ns, case[1], case[2])
        T.near(R.vc(f.rule)[4], 0.71, 1e-6, case[1] .. " leaves the closed window's rule")
    end
    T.eq(calls, before, "no Daylight UI repaint asked")

    -- Another window's switch off asks Daylight UI's repaint for that window's lines; the rule
    -- stays the later painter's.

    for _, key in ipairs({ "bagsOn", "npcOn" }) do
        R.set(ns, key, false)
        for _ = 1, 10 do stub.RunTimersOnce() end
        T.near(R.vc(f.rule)[4], 0.71, 1e-6, key .. " leaves the closed window's rule")
    end
    f:Show()
    stub.RunTimers()
    T.near(R.vc(f.rule)[4], 0.71, 1e-6, "the later painter's rule after reopening")
    T.near(R.dressedOnShow(DUI, ns, f, "character"), 0.5, 1e-6,
        "the Character window's body takes the new background as it shows")
    R.noErrors()
end)
