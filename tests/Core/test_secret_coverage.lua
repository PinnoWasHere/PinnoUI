local S = require("secret_scan")
local R = require("secret_reach")

-- Every product function that reads a game value is scanned (docs/tasks/
-- secret-scanner-model.yaml). secret_reach finds the readers from the source; each must sit in
-- one of secret_scan.lua's SCANS, inside a scanned function, or in NOTHING_SECRET below.

-- Game functions whose returns are never secret: the client's documentation marks none of them
-- (wow-api taint, forever 12.1.5-70961). A namespace is listed only where every function the
-- product calls in it is such a function.
local PLAIN_APIS = {
    GetTime = "the client's clock",
    GetCursorPosition = "the cursor's position on screen",
    GetLocale = "the client's locale",
    GetNetStats = "the connection's latency",
    C_Timer = "After and NewTicker schedule the product's callbacks; their secret flag concerns arguments",
    C_CurveUtil = "CreateCurve and CreateColorCurve make a curve from the product's own points",
    C_DurationUtil = "CreateDuration makes a duration object the product fills from GetTime",
    C_StringUtil = "CreateNumericRuleFormatter makes a formatter from the product's own steps",
}

-- Functions that reach the game but read nothing secret.
local NOTHING_SECRET = {
    { "Daylight.lua", "function Banners.Quiet()", "tests the alert's data and its kind as secrets before it reads them; test_cc_alert.lua runs it on secret ones" },
    { "UnitFrames/Player.lua", "    function I.Resting() return draws.resting and store().showResting and gameFlag(\"IsResting\") or false end",
        "reads IsResting, whose return carries no secret flag (wow-api forever 12.1.5)" },
    { "UnitFrames/PlayerAuras.lua", "local function readRestrictions()",
        "reads C_RestrictedActions.IsAddOnRestrictionActive, whose returns carry no secret flag (wow-api"
            .. " forever 12.1.5; its flag concerns arguments)" },
    { "UnitFrames/PlayerAuras.lua", 'watcher:SetScript("OnEvent", function(_, e, t, state)',
        "the payload of ADDON_RESTRICTION_STATE_CHANGED, a restriction type and state, carries no secret flag"
            .. " (wow-api forever 12.1.5)" },
    { "UnitFrames/PlayerSwing.lua", "function PS.Supported()", "tests only that C_SwingTimer and Enum exist" },
    { "UnitFrames/FrameIcons.lua", 'events:SetScript("OnEvent", function(_, event, unit)',
        "hands UNIT_FACTION's unit whole to flagged(), which is scanned and tests it as a secret first" },
    { "Settings/WorkspacePreview.lua", "    setmetatable(fx, { __index = function(_, k)",
        "names UnitClass only as a fixture key: it answers the picked fixture class, a literal token, and calls"
            .. " no game function" },
    { "Settings/WorkspaceBuffsPreview.lua", "local function name()",
        "reads C_Spell.GetSpellName of the fixtures' own spell ids, whose name the client never hides; no unit is asked" },
    { "Settings/WorkspaceBuffsPreview.lua", "local function readGroup()",
        "reads IsInGroup and IsInRaid, whether the player is in one: no unit, aura or amount" },
    { "Settings/WorkspacePlatePreview.lua", "local function gameColor(u)",
        "reads GetDifficultyColor of a sample mob's fixed difficulty: no unit is asked" },
    { "Daylight.lua", "function Daylight.Plates.PlayerTank()",
        "asks the player's own role through told(), which answers nothing for a hidden value" },
    { "Daylight.lua", "local function plateSampleParts()",
        "names UnitName only as Daylight UI's own function DUI.UnitName, tested to be there; no game function is called" },
    { "Daylight.lua", "function Daylight.Plates.DrawSample(d, o)",
        "names UnitName only as Daylight UI's own function DUI.UnitName, which answers nothing for the draw; no game function is called" },
    { "Daylight.lua", "local function sampleRow(holder, font, p)",
        "a Settings Preview's: reads C_Spell.GetSpellTexture of the two forms' fixed spell ids, and still tests it as a secret" },
    { "Windows/Windows.lua", "local function qualityColor(b, id)",
        "reads C_Item.GetItemQualityByID and C_Item.GetItemQualityColor, whose returns carry no secret flag"
            .. " (wow-api forever: secret_returns empty; their flag concerns arguments); each return is still"
            .. " tested with Geometry.Readable before use" },
    { "Settings/WorkspaceWindowPreview.lua", "function WP.Quality(q)",
        "reads C_Item.GetItemQualityColor of a sample's fixed quality, whose returns carry no secret flag (as above)" },
    { "Settings/WorkspaceWindowPreview.lua", "    function S.Ink(v)",
        "reads UnitLevel of the player alone, and still tests it with Geometry.Readable before it is used" },
    { "Windows/Windows.lua", 'itemEvents:SetScript("OnEvent", function(_, _, id) again(itemInfo, id) end)',
        "the payload of GET_ITEM_INFO_RECEIVED, an item id, carries no secret flag (wow-api forever 12.1.5);"
            .. " the id is still tested with Geometry.Readable before it is compared" },
    { "UnitFrames/PlayerSwing.lua", "    local function sampleQueued()",
        "a Settings Preview's: reads C_Spell.GetSpellName of a fixed spell id, whose return carries no secret flag"
            .. " (wow-api forever 12.1.5)" },
    { "Settings/Workspace.lua", "local function letKeysGo(root)",
        "asks which frame has the keyboard, a frame and no value of the game's, and compares it only with PinnoUI's own" },
    { "PinnoUI.lua", "local function older()",
        "reads Daylight UI's version from its .toc, whose return carries no secret flag" },
    { "UnitFrames/PlayerSwing.lua", "    function S.Halt()",
        "turns C_SwingTimer's range check off and reads no return" },
    { "Look/ClassSpecs.lua", "local function isOwn(who)",
        "reads UnitGUID of the player alone, and still tests it as a secret before it is compared; callers test who" },
    { "Daylight.lua", "    local function again(p)",
        "reads UnitGUID of a friendly plate's player and tests it as a secret before it is compared" },
    { "Settings/Profiles.lua", "local function record()",
        "reads UnitGUID of the player alone, and still tests it as a secret before it is compared or saved" },
}

local function header(file, fn) return (S.file(file).lines[fn.line]:gsub("%s+$", "")) end

T.test("coverage: every product function that reads a game value is scanned or says why not", function()
    local apis = R.apis()
    for name in pairs(PLAIN_APIS) do
        T.truthy(apis[name], name .. " is a game function the product reaches")
        apis[name] = nil
    end
    local covered, unscanned, readers = {}, {}, 0
    for _, s in ipairs(S.SCANS) do
        local fn = S.find(s[2], s[3])
        if fn then covered[fn] = true else unscanned[#unscanned + 1] = "a scan names no function: " .. s[2] .. " " .. s[3] end
    end
    local quiet = {}
    for _, e in ipairs(NOTHING_SECRET) do
        local fn = S.find(e[1], e[2])
        if not fn then unscanned[#unscanned + 1] = "NOTHING_SECRET names no function: " .. e[1] .. " " .. e[2] end
        if fn then quiet[fn] = e end
        T.truthy(#e[3] > 20, e[2] .. " has its reason")
    end
    local used = {}
    for _, file in ipairs(S.productFiles()) do
        for _, r in ipairs(R.readers(file, apis)) do
            readers = readers + 1
            local fn, ok = r.fn, false
            while fn do
                if covered[fn] then ok = true end
                if quiet[fn] then
                    ok = true
                    used[quiet[fn]] = true
                end
                fn = fn.parent
            end
            if not ok then
                unscanned[#unscanned + 1] = file .. ":" .. r.fn.line .. " " .. header(file, r.fn):gsub("^%s+", "") .. " (" .. r.why
                    .. ")"
            end
        end
    end
    for _, e in ipairs(NOTHING_SECRET) do
        if not used[e] then unscanned[#unscanned + 1] = "NOTHING_SECRET lists a function that reads no game value: " .. e[2] end
    end
    print(string.format("  %d functions read a game value; %d scans, %d read nothing secret", readers, #S.SCANS,
        #NOTHING_SECRET))
    T.eq(table.concat(unscanned, "\n"), "", "functions that read a game value and are not scanned")
end)

T.test("coverage: the coverage group's scans report nothing", function()
    T.eq(table.concat(S.run("coverage"), "\n"), "", "every maybe-secret value tested first or handed on whole")
end)

T.test("coverage: the reach finds a game read, a looked-up API and an event's payload (controls)", function()
    local apis = R.apis()
    T.truthy(apis.UnitHealth and apis.UnitClass and apis.C_SwingTimer, "free names, helpers' literals, lookups")
    local found = {}
    for _, r in ipairs(R.readers("UnitFrames/PlayerSwing.lua", apis)) do found[header("UnitFrames/PlayerSwing.lua", r.fn)] = r.why end
    T.truthy(found["    function S.OnEvent(e, ...)"], "a function handed an event's payload")
    T.truthy(found['        ev:SetScript("OnEvent", function(_, e, ...) S.OnEvent(e, ...) end)'], "an OnEvent script")
    T.truthy(found["local function readMoving()"], "a looked-up API")
end)
