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
    { "Renamed.lua", "local function running()", "asks whether an addon is there and on, which carries no secret flag (wow-api forever 12.1.5)" },
    { "Renamed.lua", "        onYes = function()", "turns the old addons off, and reads nothing from the game" },
    { "Setup/Setup.lua", "local function hero()", "tests the name as a secret before it reads it" },
    { "Setup/Pictures.lua", "local function class()", "reads the player's own class, which the game never hides" },
    { "Look/Palette.lua", "local function class()", "reads the player's own class and tests it as a secret before it keeps it" },
    { "Daylight.lua", "local function spread()", "reads the game's own setting nameplateOverlapV with C_CVar.GetCVar, whose return carries no secret flag" },
    { "Daylight.lua", "function CT.Numbers(value)", "reads the game's own settings with C_CVar.GetCVar, whose return carries no secret flag (wow-api forever 12.1.5)" },
    { "Daylight.lua", "function CT.Essentials()", "asks whether an addon is loaded, which carries no secret flag (wow-api forever 12.1.5)" },
    { "Daylight.lua", "function CT.Others()", "asks which addons are loaded and their titles, which carry no secret flag (wow-api forever 12.1.5)" },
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
        "asks which frame has the keyboard, a frame and no value of the game's, and compares it only with PenUltimate UI's own" },
    { "PenUltimateUI.lua", "local function older()",
        "reads Daylight UI's version from its .toc, whose return carries no secret flag" },
    { "UnitFrames/PlayerSwing.lua", "    function S.Halt()",
        "turns C_SwingTimer's range check off and reads no return" },
    { "Look/ClassSpecs.lua", "local function isOwn(who)",
        "reads UnitGUID of the player alone, and still tests it as a secret before it is compared; callers test who" },
    { "Buffs/Totems.lua", "local function runInk(bar, slot)",
        "reads GetTotemDuration of a plain slot, an object that carries no secret flag, and hands it whole to the client's bar" },
    { "Daylight.lua", "    local function again(p)",
        "reads UnitGUID of a friendly plate's player and tests it as a secret before it is compared" },
    { "Daylight.lua", "function Quests.Symbol(q)",
        "asks C_Texture.GetAtlasInfo whether the client has a picture, a fact of the game's own files" },
    { "Daylight.lua", "local function questClass(id)",
        "reads C_QuestInfoSystem.GetQuestClassification, whose return carries no secret flag (wow-api forever 12.1.5), and still"
            .. " tests it with plain() before it is compared" },
    { "Popups/HeadLook.lua", "function Look.Sample(_, host)",
        "a Settings Preview's: reads UnitName of the player alone and hands it whole to a text, whose width is tested as a secret" },
    { "Windows/WindowGuideBoss.lua", "local function gives(link)",
        "reads C_Item.GetItemStats of an item the guide lists, a game fact by its link; no unit or aura is asked" },
    { "Windows/WindowGuideBoss.lua", "local function item(b)",
        "reads C_Item.GetDetailedItemLevelInfo of an item the guide lists, a game fact by its link; no unit or aura is asked" },
    { "Windows/GamePage.lua", "function Game.Crop(t, name, crop)",
        "asks C_Texture.GetAtlasInfo where a picture lies, a fact of the game's own files" },
    { "Windows/GamePage.lua", "function Game.Slant(t, at, name, P, H, l0, l1, r0, r1)",
        "asks C_Texture.GetAtlasInfo where a picture lies, a fact of the game's own files" },
    { "Windows/WindowGuideTutorials.lua", "local function part(w, h)",
        "asks C_Texture.GetAtlasInfo where a picture lies, a fact of the game's own files" },
    { "Windows/WindowGuideSets.lua", "local function piece(b, row)",
        "reads C_Item.GetItemQualityByID of a set's piece, a game fact by its id; no unit or aura is asked" },
    { "Windows/WindowGuideJourney.lua", "local function kindOf(reward, form)",
        "reads C_Item.GetItemInfoInstant of a renown reward's item, a game fact by its id; no unit or aura is asked" },
    { "Windows/WindowGuideLog.lua", "local function reward(r, points, now)",
        "reads C_Item.GetItemIconByID of the month's reward, a game fact by its id; no unit or aura is asked" },
    { "Windows/WindowGuideLog.lua", "function Log.Task(b)",
        "holds the server's clock against the end of an event the game lists; no unit or aura is asked" },
    { "Windows/WindowGuideSuggest.lua", "local function paintReward(s, o, v)",
        "reads C_Item.GetItemQualityByID of a suggestion's reward, a game fact by its link; no unit or aura is asked" },
    { "Windows/WindowHousingLevel.lua", "local function paintFavor(p, v)",
        "reads C_Housing.GetHouseLevelFavorForLevel of a level's number, whose return carries no secret flag; no unit or aura is asked" },
    { "Windows/WindowHousingWork.lua", "local function entry(b, data)",
        "holds UnitName of the player alone against a name in the neighborhood's log; no other unit or aura is asked" },
    { "Windows/WindowHousingWork.lua", "function Work.paint()",
        "asks C_NeighborhoodInitiative.IsPlayerInNeighborhoodGroup, whose return carries no secret flag; no unit or aura is asked" },
    { "Windows/WindowHousingCatalog.lua", "local function about(info)",
        "reads the names of a piece of decor's kind by its id, a game fact whose return carries no secret flag; no unit or aura is asked" },
    { "Windows/WindowWardrobe.lua", "local function paintSlots(items)",
        "reads the player's own slot numbers and their pictures, which go to a texture whole; no unit or aura is asked" },
    { "Windows/WindowWardrobe.lua", "local function paintPiece(_, p)",
        "reads C_TransmogCollection.GetSourceInfo of the piece's own source id, a game fact; no unit or aura is asked" },
    { "Windows/WindowJournals.lua", "local function mountRow(b)",
        "reads C_MountJournal's facts of the row's own mount id, whose returns carry no secret flag; no unit or aura is asked" },
    { "Windows/WindowPets.lua", "local function quality(petID)",
        "reads C_PetJournal.GetPetStats of a pet in your own journal by its id, for its quality; no unit or aura is asked" },
    { "Windows/WindowPets.lua", "local function paintTeam()",
        "reads C_PetJournal.GetPetStats of your own team by their ids, as the page's own code does; no unit or aura is asked" },
    { "Windows/WindowCollections.lua", "local function paintToy(b)",
        "reads C_ToyBox.GetToyInfo of the page's own item id, a game fact whose return carries no secret flag; no unit or aura is asked" },
    { "Windows/WindowMap.lua", "local function shield(l, state, size, x, y)",
        "asks C_Texture.GetAtlasInfo whether two of the game's pictures, named here, are there; no unit or aura is asked" },

    -- The map's own quest log and events. "No secret flag" is wow-api's answer for retail and forever, 12.1.5.

    { "Windows/WindowMap.lua", "local function symbol(l, id, state, size, x, y)",
        "reads C_QuestInfoSystem.GetQuestClassification of a quest in the player's own log, whose return carries no secret flag" },
    { "Windows/WindowMap.lua", "local function counted()",
        "reads C_QuestLog.GetNumQuestLogEntries and GetInfo, the player's own log, whose returns carry no secret flag" },
    { "Windows/WindowMap.lua", "local function chapter(campaign)",
        "reads C_CampaignInfo's chapters and state of a campaign in the player's own log, whose returns carry no secret flag" },
    { "Windows/WindowMap.lua", "local function questLeaf(l, v, r)",
        "reads C_QuestLog.IsComplete and IsFailed of a quest in the player's own log, whose returns carry no secret flag" },
    { "Windows/WindowMap.lua", "function quests.paint()",
        "reads the tracked quest's id and how many quests the log holds and may hold, whose returns carry no secret flag" },
    { "Windows/WindowMap.lua", "function quests.tick()",
        "reads C_SuperTrack.GetSuperTrackedQuestID, the player's own choice, whose return carries no secret flag" },
    { "Windows/WindowMap.lua", "local function objectives(id)",
        "reads the goals of a quest in the player's own log; no unit or aura is asked. GetLogIndexForQuestID carries no secret flag."
            .. " GetNumQuestLeaderBoards and GetQuestLogLeaderBoard are not in the client's documentation, so nothing says either way;"
            .. " an error there gives the map back to the game's look" },
    { "Windows/WindowMap.lua", "local function reward(l, v, b, x, y, w, i)",
        "reads the rarity of a reward in the player's own log and its color; no unit or aura is asked. GetItemQualityColor carries no"
            .. " secret flag. GetQuestLogChoiceInfo and GetQuestLogRewardInfo are not in the client's documentation, as above" },
    { "Windows/WindowMap.lua", "    draw(o, function(x) symbol(x, id, C_QuestLog.IsComplete(id)",
        "reads C_QuestLog.IsComplete of the quest shown, whose return carries no secret flag" },
    { "Windows/WindowMap.lua", "local function eventCard(l, v, r)",
        "reads C_EventScheduler.GetEventZoneName of an event on the game's own list, whose return carries no secret flag" },
    { "Windows/BubbleTalk.lua", "function Talk.Heard(event, text, name, guid)",
        "takes a chat line's words, name and guid through plain(), which answers nothing for a hidden value, before it reads them" },
    { "Windows/BubbleTalk.lua", 'ears:SetScript("OnEvent", function(_, event, text, name, ...)',
        "hands the line whole to Talk.Heard, which tests each value as a secret first" },
    { "Look/Style.lua", "function Style.AccentDeep()",
        "reads UnitClass of the player alone, whose class the game never hides, to pick the class's deeper color" },
    { "Daylight.lua", "function Banners.HeldFor()", "tests the alert's data and its time left as secrets before it reads them; test_cc_alert.lua runs it on secret ones" },
    { "Look/Moves.lua", "function Moves.Pressed()", "asks which button was clicked and what is under the mouse: a frame and no value of a unit's" },
    { "Popups/AlertMoves.lua", "function Alert.Leave(p, live)", "asks whether the player is dead, whose return carries no secret flag" },
    { "Settings/WorkspaceChat.lua", "local function stamp()", "asks for the player's own chat time setting; no unit or aura is asked" },
    { "Settings/WorkspacePreview.lua", "function WPv.Me()",
        "asks about the player alone; each word is tested as a secret first, and health goes to a text's setter whole" },
    { "Popups/ReadyWords.lua", "local function known(id)", "asks about an ability of the list, through plain(), which answers nothing for a hidden value" },
    { "Popups/ReadyWords.lua", "local function usable(a)", "takes both answers through plain(), which answers nothing for a hidden value" },
    { "Popups/ReadyWords.lua", "local function cooling(a, now)", "takes isActive and isOnGCD through plain(), and goes by its own clock when they are hidden" },
    { "Popups/ReadyWords.lua", "local function say(a, now)", "takes the ability's name through plain(), and says nothing when it is hidden" },
    { "Popups/ReadyWords.lua", 'events:SetScript("OnEvent", function(_, event, _, _, id)', "hands the spell's id to used(), which takes it through plain() first" },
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
