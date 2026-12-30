local stub = require("stub")
local R = require("reach")
local BW = require("bagworld")
local CW = require("charworld")
local A = require("lua_ast")
local S = require("secret_scan")

-- Codex review 3 of p3-window-reach (docs/tasks/p3-window-reach-review3.md): a later painter's tab
-- line (finding 3), the profile upgrade's registration (finding 6) and the injected faults. An import
-- before its reload (findings 1 and 2) is test_import_stand_down's. Findings 4 and 5 are budgets:
-- test_windows_reach_perf and lag_drag's spread (file t).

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

-- The game's profile encoder, faked as Daylight UI's own tests fake it (test_profiles.lua).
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

-- Daylight UI and PinnoUI on the saved variables saved, with the Character window's and the
-- bags' worlds. opts.version: Daylight UI's version; opts.after(DUI): runs once Daylight UI is
-- loaded, before PinnoUI.
local function loadSaved(saved, opts)
    opts = opts or {}
    local DUI, ns = stub.LoadPlugin({ module = true, bags = true, before = function()
        stub.addonMeta.DaylightUI = { Version = opts.version or "3.4" }
        CW.world({ items = { Head = CW.item("Crown", { quality = 3 }) }, skills = {
            CW.skill("Class Skills", { isHeader = true, skillID = 7 }),
            CW.skill("Defense", { skillLineCategoryID = 7, rank = 300, maxRank = 300 }),
        } })()
        BW.world()()
        fakeEncoding()
        _G.DaylightUIDB = saved
    end, after = opts.after })
    stub.RunTimers()
    return DUI, ns
end

-- The profile in use as shared text.
local function text(DUI)
    local P = DUI.Profiles
    return P.Encode(P.Snapshot())
end

-- Daylight UI's import box, into the profile in use with every part, then Later on its reload.
local function importLater(DUI, txt)
    stub.Dismiss()
    DUI.Profiles.ShowImport()
    local box = _G.DaylightUIProfileBox
    box.edit:SetText(txt)
    box.mode.into:GetScript("OnClick")()
    T.truthy(box.mode.into.on, "fixture: into the profile in use")
    box.go:GetScript("OnClick")()
    T.falsy(box:IsShown(), "fixture: imported: " .. tostring(box.status.__text))
    if not stub.Asked() and DUI.Installer and DUI.Installer.Done then DUI.Installer.Done() end
    T.eq(stub.Asked(), "profileReload", "fixture: asked to reload")
    stub.Answer(false)
    stub.RunTimers()
end

-- The Windows page's General tab: every control by label.
local function general(ns)
    ns.Workspace.Open("windows")
    ns.Workspace.SelectTab(1)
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

local function click(c)
    c.hit:GetScript("OnClick")(c.hit)
    stub.RunTimers()
end

local function stored(ns, key) return ns.mod.db.windows[key] end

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

local function openCharacter(DUI)
    ToggleCharacter(DUI.IS_RETAIL and "ReputationFrame" or "SkillsFrame")
    DUI.Char.Follow.Tick()
    stub.RunTimers()
    T.truthy(DaylightUICharacter:IsShown(), "fixture: the Character window open")
end

-- == Finding 3: a later painter's tab line ==

-- A later painter claims nothing and paints the picked Skills tab's line at 71%. A setting that
-- reaches other Character roles, and another window's switch, leave that line as it left it.
T.test("windows reach review 3: Character settings of other roles and the NPC switch leave a later painter's tab line", function()
    local DUI, ns = loadSaved(nil)
    R.set(ns, "enabled", true)
    local f = DaylightUICharacter
    local calls = 0
    local function picked()
        for _, b in ipairs(f.tabs or {}) do
            if b.picked then return b end
        end
    end
    DUI.API.For("Peer").Paint("window", function(w)
        calls = calls + 1
        local b = w == f and picked()
        if b and type(b.line) == "table" then b.line:SetVertexColor(0.9, 0.8, 0.7, 0.71) end
    end)
    openCharacter(DUI)
    DUI.Char.Window.ShowPage("character")
    stub.RunTimers()
    local page = DUI.IS_RETAIL and "reputation" or "skills"
    DUI.Char.Window.ShowPage(page)
    stub.RunTimers()
    local b = picked()
    T.truthy(b and b.id == page, "fixture: the page picked")
    b.line:SetVertexColor(0.9, 0.8, 0.7, 0.71)
    T.near(R.vc(b.line)[4], 0.71, 1e-6, "fixture: the later painter's tab line")
    local before = calls
    for _, case in ipairs({ { "sectionAlpha", 0.3 }, { "trackAlpha", 0.35 }, { "fillAlpha", 0.5 },
        { "washAlpha", 0.5 }, { "washSize", 1 }, { "rarityAlpha", 0.5 }, { "sideAlpha", 0.5 },
        { "sectionAlpha", 0.5 }, { "sideAlpha", 0.5 }, { "footerAlpha", 0.5 } }) do
        R.set(ns, case[1], case[2])
        for _ = 1, 5 do stub.RunTimersOnce() end
        T.near(R.vc(b.line)[4], 0.71, 1e-6, case[1] .. " leaves the later painter's tab line")
    end
    T.eq(calls, before, "no Daylight UI repaint asked for them")

    -- The NPC switch off asks Daylight UI's repaint for the NPC window's lines; the queued work
    -- after it leaves the tab line as the later painter painted it in that repaint.

    R.set(ns, "npcOn", false)
    for _ = 1, 10 do stub.RunTimersOnce() end
    T.near(R.vc(b.line)[4], 0.71, 1e-6, "the NPC switch off leaves the later painter's tab line")

    -- The tab line's own setting still reaches it.

    R.set(ns, "tabAlpha", 0.5)
    T.near(R.vc(ns.Windows.Kit.Sheet.Plate(b).fill)[4], 0.5, 1e-6, "the active tab's opacity reaches its plate")
    R.noErrors()
end)

-- == Finding 6 and the injected faults: the profile upgrade ==

-- An old profile's text (windows on, no switch, no mark), imported into the profile in use: the
-- Character window alone after the reload. Each error reported must name refused, when given.
local function oldImportedOn(opts, what, refused)
    local DUI, ns = loadSaved(nil, opts)
    R.set(ns, "enabled", true)
    local snap = DUI.Profiles.Snapshot()
    snap.modules.PinnoUI.start = nil
    local w = snap.modules.PinnoUI.windows
    w.schema = nil
    for _, win in ipairs(ns.Style.WINDOW.windows) do w[win[1] .. "On"] = nil end
    w.enabled = true
    local txt = DUI.Profiles.Encode(snap)
    R.set(ns, "enabled", false)
    importLater(DUI, txt)
    local _, ns2 = loadSaved(logout(), opts)
    characterOnly(ns2, what .. ", after the reload")
    if refused then
        for _, e in ipairs(stub.errors) do T.truthy(tostring(e):find(refused, 1, true), "only the refusal: " .. tostring(e)) end
    else
        R.noErrors()
    end
    return DUI, ns
end

T.test("windows reach review 3: a missing profile upgrade list keeps an imported old profile's Character window alone", function()
    local _, ns = oldImportedOn({ after = function(DUI) DUI.DB.RegisterUpgrade = nil end }, "no RegisterUpgrade")
    T.eq(ns.Windows.Upgrading, false, "no upgrade registered")
end)

T.test("windows reach review 3: a raising RegisterUpgrade reports failure, and an imported old profile keeps the Character window alone", function()
    local _, ns = oldImportedOn({ after = function(D) D.DB.RegisterUpgrade = function() error("refused") end end },
        "a raising RegisterUpgrade", "refused")
    T.eq(ns.Windows.Upgrading, false, "the registration is reported failed")
    T.eq(ns.Daylight.OnProfileBuilt(function() end), false, "OnProfileBuilt answers false")
end)

-- A windows value of the wrong kind in a shared profile: Daylight UI drops it after the upgrades
-- and fills a fresh table. That table is a fresh profile's: every window once turned on.
for _, bad in ipairs({ false, "windows" }) do
    T.test(("windows reach review 3: an imported windows value of %s is a fresh profile's"):format(type(bad)), function()
        local DUI, ns = loadSaved(nil)
        local snap = DUI.Profiles.Snapshot()
        snap.modules.PinnoUI.windows = bad
        local txt = DUI.Profiles.Encode(snap)
        importLater(DUI, txt)
        local _, ns2 = loadSaved(logout())
        T.eq(stored(ns2, "schema"), ns2.Windows.SCHEMA, "marked")
        click(general(ns2)["PinnoUI windows"])
        T.eq(stored(ns2, "enabled"), true, "fixture: on")
        everyWindow(ns2, "turned on after the reload")
        R.noErrors()
    end)
end

-- The upgrade's table reader on a secret, run as the client runs it: every operand an operation
-- reads and every value a truth test reads raises on a secret (lua_ast's printer, as
-- test_secret_generated runs its cases).
local RAISED = {}
local function check1(a)
    if issecretvalue(a) then error(RAISED, 2) end
    return a
end

local HOOKS = {
    late = true,
    use = function(s) return "__U(" .. s .. ")" end,
    test = function(s) return "__U(" .. s .. ")" end,
    iter = function(s) return "__G(" .. s .. ")" end,
    method = function(o, n, args) return "__M(" .. o .. ", \"" .. n .. "\")(" .. args .. ")" end,
}

T.test("windows reach review 3: the upgrade's table reader never compares a secret", function()
    local body = S.body("Windows/Windows.lua", "local function tableOf(")
    T.truthy(#body > 0, "fixture: tableOf found")
    local src = "local secret = ...\n" .. body .. "\nreturn tableOf"
    local fn = assert(loadstring(A.print(assert(A.parse(src)), HOOKS)))
    setfenv(fn, { __U = check1, __G = function(f, ...) return check1(f), ... end,
        __M = function(o, n) local m = check1(o[n]); return function(...) return m(o, ...) end end,
        rawget = rawget, rawset = rawset, type = type })
    local tableOf = fn(function(v) return issecretvalue(v) end)
    for _, v in ipairs({ stub.Secret(false), stub.Secret("x"), stub.Secret({}) }) do
        local t = { k = v }
        local ok, got = pcall(tableOf, t, "k")
        T.truthy(ok, "no secret read: " .. tostring(got == RAISED and "raised on the secret" or got))
        T.isnil(got, "a secret is no table to mark")
        T.truthy(rawequal(t.k, v), "and is left in place")
    end
    local t = { k = false }
    local ok, got = pcall(tableOf, t, "k")
    T.truthy(ok and type(got) == "table" and t.k == got, "a plain value of the wrong kind becomes a fresh table")
end)
