-- Retail's adventure guide (the game's EncounterJournal) in the look of Daylight UI's windows, as Study 078 draws it. Shells.lua draws its box and
-- its title's tag and says when it stands in PenUltimate UI's look (Guide.Stand).
--
-- - Every page: a header strip with the window's tabs in it, and the open page's name on the title's tag. WindowControls.lua draws a tab's plate.
-- - Its parts with a file of their own come in through Guide.Add. A page with no drawing keeps the game's layout, under the header.
-- - Dungeons and Raids: the expansion and the search in one row, and a picture for each, three in a row, with its name on a tag. The one under
--   the pointer has a white line and a gold tag.
--
-- The game keeps every word, picture, number and click.

local _, ns = ...
if not ns.ready or not ns.Daylight.Retail() then return end

local Daylight, Style, Render, Passage, Media = ns.Daylight, ns.Style, ns.Render, ns.Passage, ns.Media
local Game, C = ns.GamePage, Style.COMIC
local U, hang = Game.U, Game.Hang

local Guide = {}
ns.WindowGuide = Guide
Game.Add("EncounterJournal", Guide)

-- In reference px (Study 078). expansion: the dropdown's place on the lists and on Journeys. search: the box's on the lists and on
-- Item Sets. tile: a picture's size, the first one's place and the distance to the next, its lines, its tag's place from its bottom left and the
-- size of its words, and the part of the game's picture that shows, inside its clear margin.
local HEAD = Game.HEAD
local AT = { wide = 1040, high = 740, head = HEAD.head, rule = HEAD.rule, dots = 132,
    expansion = { list = { 27, 72, 210, 26 }, journeys = { 728, 72, 222, 26 } }, search = { list = { 784, 72, 228, 26 }, sets = { 249, 72, 228, 26 } },
    tile = { wide = 309, high = 126, x = 28, y = 121, across = 18, down = 20, over = 8, edge = 3, line = 5, tag = { -7, 36, 19 }, crop = { left = 0.0195, right = 0.664, top = 0.108, bottom = 0.634 } },
    scroll = { x = 1014, y = 115, wide = 9, foot = 14 } }

local TABS = { "JourneysTab", "MonthlyActivitiesTab", "suggestTab", "dungeonsTab", "raidsTab", "LootJournalTab", "TutorialsTab" }

local page = Game.New()
Guide.page, Guide.AT = page, AT
local undo, place = page.undo, page.Place
local on, wanted, followed = false, false, false
local font                                          -- the windows' font it was dressed in
local made = {}                                     -- PenUltimate UI's pieces, by the frame they are on
local parts = {}                                    -- the parts of the window, in the order they came in
local titled                                        -- its title on its tag (Windows.lua), while it has one
local List = {}                                     -- Dungeons and Raids

-- Part p of the window: whole(window) says whether the game has every piece p asks for, dress(window) lays it out and paint(v) colors it, and
-- p.on says it is dressed. name(window) gives the title and the words beside it while p is what is open, else nil. away(), if it has one, takes
-- off what it keeps a record of its own for.
function Guide.Add(p) parts[#parts + 1] = p end

local function journal() return rawget(_G, "EncounterJournal") end

function Guide.On() return on end

-- PenUltimate UI's pieces on region r. Read only.
function Guide.Of(r) return made[r] end

-- == The title ==

local function tabOpen(f)
    for _, key in ipairs(TABS) do if f[key] and f[key]:GetID() == f.selectedTab then return f[key] end end
end

-- The window is named after what is open, and what more there is to say of that stands beside the title.
function Guide.Follow()
    local f = journal()
    if not on then return end
    local name, line
    for _, p in ipairs(parts) do
        if p.on and p.name and not name then name, line = p.name(f) end
    end
    local tab = tabOpen(f)
    name = name or tab and tab:GetText()
    if name then f.TitleContainer.TitleText:SetText(name) end
    if titled then ns.Windows.Kit.Beside.Say(f, titled, line) end
end

-- t: the window's title as it stands on its tag, nil: on none.
function Guide.Titled(t)
    if titled and not t then ns.Windows.Kit.Beside.Away(journal()) end
    titled = t and t.on and t or nil
    Daylight.Run(Guide.Follow)
end

-- == What the game places again ==

local function move(r, ...)
    r:ClearAllPoints()
    r:SetPoint(...)
end

local function relayTabs()
    if on then Game.LayTabs(journal(), TABS, move) end
end

local function relayExpansion()
    local f = journal()
    if not on then return end
    local at = f.selectedTab == f.JourneysTab:GetID() and AT.expansion.journeys or AT.expansion.list
    local b = f.instanceSelect.ExpansionDropdown
    move(b, "TOPLEFT", f, "TOPLEFT", at[1] * U, -at[2] * U)
    b:SetSize(at[3] * U, at[4] * U)
end

-- Whether a journey is open in the place of the list (WindowGuideJourneys.lua).
function Guide.InJourney() return false end

-- The way back (Home and what follows it) shows over what a list opens. On a list of its own it would lead nowhere. The search is on the lists
-- alone: the page of a dungeon or a boss has its picture there.
local function relayWay()
    local f = journal()
    local tab = tabOpen(f)
    local has = tab == f.dungeonsTab or tab == f.raidsTab or tab == f.JourneysTab
    f.navBar:SetShown(has and (not on or f.encounter:IsShown() or Guide.InJourney()))
    if tab == f.dungeonsTab or tab == f.raidsTab then f.searchBox:SetShown(not (on and f.encounter:IsShown())) end
    if not List.on then return end
    local at = tab == f.LootJournalTab and AT.search.sets or AT.search.list
    move(f.searchBox, "TOPLEFT", f, "TOPLEFT", at[1] * U, -at[2] * U)
end

-- What the game opened in the window: the way back and the title follow.
function Guide.Opened()
    if not on then return end
    relayWay()
    Guide.Follow()
end

-- == Dungeons and Raids ==

Guide.Add(List)

local function lightTile(b)
    local o = made[b]
    if not List.on then return end
    local lit = Passage.Lit(o)
    Render.Paint(o.line, C.white, lit)
    Render.Paint(o.edge, C.ink, 1)
    o.tag.Paint(Style.Toward(C.paper, C.gold, lit))
end

local function makeTile(b)
    local T = AT.tile
    local o = { line = Render.Solid(b, "BACKGROUND", -3), edge = Render.Solid(b, "BACKGROUND", -2), tag = Game.Tag(b, b.name, T.tag[3], -3) }
    hang(o.line, b, -T.line, -T.line, T.wide + 2 * T.line, T.high + 2 * T.line)
    hang(o.edge, b, -T.edge, -T.edge, T.wide + 2 * T.edge, T.high + 2 * T.edge)
    o.tag.box:SetPoint("TOPLEFT", b, "BOTTOMLEFT", T.tag[1] * U, T.tag[2] * U)
    made[b] = o
    for name, is in pairs({ OnEnter = true, OnLeave = false }) do
        b:HookScript(name, function() if List.on then Passage.Light(o, is, function() lightTile(b) end) end end)
    end
    b:HookScript("OnHide", function() Passage.Forget(o) end)
    return o
end

-- Tile b as the game has just filled it.
local function tile(b)
    if not (List.on and b.bgImage) then return end
    local o, T = made[b] or makeTile(b), AT.tile
    if not o.on then
        o.on = true
        undo[#undo + 1] = function()
            o.on = false
            for _, t in ipairs({ o.line, o.edge }) do Render.Paint(t, C.ink, 0) end
            Passage.Forget(o)
        end
        for _, key in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture" }) do page.Blank(b[key](b)) end
        local crop = { b.bgImage:GetTexCoord() }
        b.bgImage:SetTexCoord(T.crop.left, T.crop.right, T.crop.top, T.crop.bottom)
        undo[#undo + 1] = function() b.bgImage:SetTexCoord(unpack(crop)) end
        o.tag.Dress(page)
    end
    lightTile(b)
end

function List.whole(f)
    local r = f.instanceSelect
    return r and r.bg and r.evergreenBg and r.Title and r.ExpansionDropdown and r.ScrollBox and r.ScrollBox:GetView() and r.ScrollBar and f.searchBox and f.navBar and true or false
end

function List.dress(f)
    local r, T, S = f.instanceSelect, AT.tile, AT.scroll
    for _, t in ipairs({ r.bg, r.evergreenBg, r.Title }) do page.Fade(t) end
    page.Search(f, f.searchBox, AT.search.list)
    page.Dropdown(f, r.ExpansionDropdown, AT.expansion.list)
    page.Points(r.ScrollBox, { "TOPLEFT", f, "TOPLEFT", (T.x - T.over) * U, -(T.y - T.over) * U }, { "BOTTOMRIGHT", f, "BOTTOMRIGHT", -(AT.wide - S.x + 4) * U, 5 * U })
    page.ScrollBar(r.ScrollBar, { "TOPLEFT", f, "TOPLEFT", S.x * U, -S.y * U }, { "BOTTOMRIGHT", f, "BOTTOMLEFT", (S.x + S.wide) * U, S.foot * U })
    local view = r.ScrollBox:GetView()
    local padding, stride, size = view:GetPadding(), view.stride, view.elementSize
    local function relay() if r.ScrollBox:HasDataProvider() then r.ScrollBox:Rebuild(ScrollBoxConstants.RetainScrollPosition) end end
    view:SetPadding(T.over * U, T.over * U, T.over * U, 0, T.across * U, T.down * U)
    view:SetStride(3)
    view:SetElementSize(T.wide * U, T.high * U)
    undo[#undo + 1] = function()
        view.padding, view.elementSize = padding, size
        view:SetStride(stride)
        view:ClearCachedData()
        relay()
    end
    relay()
end

function List.paint()
    local r = journal().instanceSelect
    page.PaintScroll(r.ScrollBar)
    r.ScrollBox:ForEachFrame(tile)
end

-- == On and off ==

local function paint()
    local v = ns.Windows.Values()
    if not (on and v) then return end
    page.PaintGround(v)
    for _, p in ipairs(parts) do if p.on then p.paint(v) end end
end

local function away()
    if not on then return end
    on = false
    for _, p in ipairs(parts) do
        p.on = false
        if p.away then p.away() end
    end
    page.Back()
end

local function follow(f)
    if followed then return end
    followed = true
    f:HookScript("OnShow", function()
        relayTabs()
        Guide.Follow()
    end)
    hooksecurefunc("EncounterJournal_AnchorExpansionDropdown", relayExpansion)
    f.encounter:HookScript("OnShow", relayWay)
    hooksecurefunc("EJ_ContentTab_Select", Guide.Opened)
    ScrollUtil.AddInitializedFrameCallback(f.instanceSelect.ScrollBox, function(_, b) tile(b) end, Guide)
end

local function dress(f)
    local file = Media.WindowFile("strong")
    if on and font == file then return paint() end
    away()
    on, font = true, file
    local w, h, name = f:GetWidth(), f:GetHeight(), f.TitleContainer.TitleText
    local was = name:GetText()
    f:SetSize(AT.wide * U, AT.high * U)
    undo[#undo + 1] = function()
        f:SetSize(w, h)
        name:SetText(was)
        relayWay()
    end
    page.Ground(f, AT)
    page.Fade(f.inset)
    Game.LayTabs(f, TABS, function(b, ...) place(b, nil, nil, ...) end)
    place(f.CloseButton, nil, nil, "CENTER", f, "TOPRIGHT", -HEAD.close[1] * U, -HEAD.close[2] * U)
    for _, p in ipairs(parts) do
        if p.whole(f) then
            p.on = true
            p.dress(f)
        end
    end
    follow(f)
    relayExpansion()
    relayWay()
    paint()
    Guide.Follow()
end

local function settle()
    local f = journal()
    if not wanted then return away() end
    if not (f and f.TutorialsTab and f.TitleContainer and f.inset) then return end
    if not Daylight.Run(dress, f) then away() end
end

-- The window f stands in PenUltimate UI's look, or no more.
function Guide.Stand(_, now)
    wanted = now
    if InCombatLockdown() then return Daylight.AfterCombat(settle, "windowguide") end
    settle()
end
