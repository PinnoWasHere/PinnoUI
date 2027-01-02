-- Retail's housing dashboard (the game's HousingDashboardFrame) in the look of Daylight UI's windows, as Study 078 draws it. Shells.lua draws its
-- box and its title's tag and says when it stands in PenUltimate UI's look (Housing.Stand).
--
-- - Every page: a header strip with the window's three pages as words in it, where the game has pictures down its side.
-- - House: Endeavors and House level as chips, the way to the house finder and the player's houses in one row.
-- - Its pages with a file of their own come in through Housing.Add. A page with no drawing keeps the game's layout, under the header.
--
-- The game keeps every word, picture, number and click, but for the words on the three pages.

local _, ns = ...
if not ns.ready or not ns.Daylight.Retail() then return end

local Daylight, Style, Passage, Media = ns.Daylight, ns.Style, ns.Passage, ns.Media
local Game = ns.GamePage
local U = Game.U

local Housing = {}
ns.WindowHousing = Housing
Game.Add("HousingDashboardFrame", Housing)

-- In reference px (Study 078). chips, finder and house: the row under the header. under: how far a page with no drawing goes down for the header.
-- none: the picture of a player with no house, from the window's sides, and the button on it.
local HEAD = Game.HEAD
local AT = { wide = 1040, high = 740, head = HEAD.head, rule = HEAD.rule, dots = 132, under = 34,
    chips = { x = 24, mid = 85, high = 28, pad = 14, gap = 9, size = 16 }, finder = { right = 770, y = 70, high = 30, pad = 14, size = 16 }, house = { 788, 72, 224, 26 },
    none = { side = 5, top = HEAD.head + HEAD.rule, wide = 190, high = 38, size = 20 } }

local TABS = { "HouseInfoTabButton", "CatalogTabButton", "CollectionTabButton" }
local WORDS = { HouseInfoTabButton = "House", CatalogTabButton = "Catalog", CollectionTabButton = "Blueprints" }

local page = Game.New()
Housing.page, Housing.AT = page, AT
local undo, place = page.undo, page.Place
local on, wanted, followed = false, false, false
local font                                          -- the windows' font it was dressed in
local made = {}                                     -- PenUltimate UI's plates, by the game's button they are on
local parts = {}                                    -- the pages with a drawing
local titled                                        -- its title on its tag (Windows.lua), while it has one

-- Page p of the window: whole(window) says whether the game has every piece p asks for, dress(window) lays it out and paint(v) colors it, and
-- p.on says it is dressed.
function Housing.Add(p) parts[#parts + 1] = p end

local function dashboard() return rawget(_G, "HousingDashboardFrame") end

function Housing.On() return on end

-- PenUltimate UI's plate on button b. Read only.
function Housing.Of(b) return made[b] end

local function plate(b, W, H, kind)
    made[b] = made[b] or Game.Plate(b, W, H, nil, kind)
    made[b].f:Show()
    undo[#undo + 1] = function() made[b].f:Hide() end
    return made[b]
end

Housing.Plate = plate

-- Button b, with a picture of the game's where the drawing has words, as a gold plate at at, { x, y, width, height } from the window's top left.
function Housing.Gold(b, at)
    page.Put(dashboard(), b, at)
    page.Clear(b)
    return plate(b, at[3], at[4], "main")
end

-- == The title and the pages ==

-- The window keeps its name, and the open page's stands beside it.
function Housing.Follow()
    local f = dashboard()
    if not on then return end
    f.TitleContainer.TitleText:SetText(f.houseInfoTab.titleText)
    local line
    for _, key in ipairs(TABS) do
        local b = f[key]
        local picked = b == f.activeTab.tabButton
        made[b].Pick(picked)
        made[b].paint(nil, Passage.Lit(made[b]))
        if picked and b ~= f.HouseInfoTabButton then line = WORDS[key] end
    end
    if titled then ns.Windows.Kit.Beside.Say(f, titled, line) end
end

-- t: the window's title as it stands on its tag, nil: on none.
function Housing.Titled(t)
    if titled and not t then ns.Windows.Kit.Beside.Away(dashboard()) end
    titled = t and t.on and t or nil
    Daylight.Run(Housing.Follow)
end

local function layTabs(f)
    Game.LayTabs(f, TABS, function(b, ...)
        place(b, nil, nil, ...)
        page.Clear(b)
        page.Blank(b.TabGlow)                       -- the game's animation gives it an opacity
    end, WORDS)
    local P = ns.WindowControls.PLATE
    for _, key in ipairs(TABS) do
        local b = f[key]
        local o = plate(b, 1, P.high, "tab")
        o.f:SetWidth(b:GetWidth())
        o.f:ClearAllPoints()
        o.f:SetPoint("CENTER", b, "CENTER", 0, 0)
        o.Say(WORDS[key], P.size)
    end
end

-- == The row under the header ==

-- The game's two tabs of the House page, once it has made them: Endeavors first.
local function chips()
    local f = dashboard()
    local content = f.HouseInfoContent.ContentFrame
    if not (on and content.tabsInitialized) then return end
    local list = {}
    for i, id in ipairs({ content.endeavorTabID, content.houseUpgradeTabID }) do
        local b = content.TabSystem:GetTabButton(id)
        if not (made[b] and made[b].f:IsShown()) then
            place(b, nil, nil, "LEFT", f, "TOPLEFT", 0, 0)
            page.Clear(b)
            plate(b, 1, AT.chips.high)
            page.Own(b)
        end
        list[i] = { b = b, o = made[b], word = b.tabText, picked = content.TabSystem.selectedTabID == id }
    end
    Game.Chips(f, AT.chips, list)
end

local function layRow(f)
    local info, N = f.HouseInfoContent, AT.finder
    page.Points(info.ContentFrame, { "TOPLEFT", f, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0 })
    local wide = Game.WordWide(info.HouseFinderButton:GetText(), f) / U * N.size / ns.WindowControls.PLATE.size + 2 * N.pad
    page.Button(info.HouseFinderButton, wide, N.high, nil, false, N.size, "TOPRIGHT", f, "TOPLEFT", N.right * U, -N.y * U)
    page.Put(f, f.HouseDropdown, AT.house)
    page.Dropdown(f, f.HouseDropdown.Dropdown, AT.house)
end

-- == A player with no house ==

local function layNone(f)
    local none, N = f.HouseInfoContent.DashboardNoHousesFrame, AT.none
    page.Points(none.Background, { "TOPLEFT", f, "TOPLEFT", N.side * U, -N.top * U }, { "BOTTOMRIGHT", f, "BOTTOMRIGHT", -N.side * U, N.side * U })
    page.Face(none.TitleText, Media.FontFile(Style.TYPE.title.font), 24)
    page.Face(none.SubtitleText, Media.WindowFile("body"), 17)
    page.Button(none.NoHouseButton, N.wide, N.high, nil, true, N.size, none.NoHouseButton:GetPoint(1))
end

-- == On and off ==

-- The game sizes the window by its page. With no house it is as small as the game's picture.
local function resize()
    local f = dashboard()
    if on and not f.HouseInfoContent.DashboardNoHousesFrame:IsVisible() then f:SetSize(AT.wide * U, AT.high * U) end
end

local function paint()
    local f, v = dashboard(), ns.Windows.Values()
    if not (on and v) then return end
    local info = f.HouseInfoContent
    local none = info.DashboardNoHousesFrame
    page.PaintGround(v)
    page.PaintButton(info.HouseFinderButton)
    page.PaintButton(none.NoHouseButton)
    page.Letters(none.TitleText, v.controlText.color)
    page.Letters(none.SubtitleText, Style.TRACKER.quiet)
    Housing.Follow()
    chips()
    for _, p in ipairs(parts) do if p.on then p.paint(v) end end
end

local function away()
    if not on then return end
    on = false
    for _, p in ipairs(parts) do p.on = false end
    page.Back()
end

local function follow(f)
    if followed then return end
    followed = true
    local content = f.HouseInfoContent.ContentFrame
    hooksecurefunc(f, "SetTab", Housing.Follow)
    hooksecurefunc(f, "UpdateSizeToContent", resize)
    hooksecurefunc(content, "UpdateTabs", chips)
    hooksecurefunc(content.TabSystem, "Layout", chips)
    hooksecurefunc(content.TabSystem, "SetTabVisuallySelected", chips)
end

local function dress(f)
    local file = Media.WindowFile("strong")
    if on and font == file then return paint() end
    away()
    on, font = true, file
    local name = f.TitleContainer.TitleText
    undo[#undo + 1] = function()
        f:UpdateSizeToContent(f.activeTab.contentFrame)
        name:SetText(f.activeTab.titleText)
    end
    page.Ground(f, AT)
    layTabs(f)
    place(f.CloseButton, nil, nil, "CENTER", f, "TOPRIGHT", -HEAD.close[1] * U, -HEAD.close[2] * U)
    layRow(f)
    layNone(f)
    page.Points(f.CollectionContent, { "TOPLEFT", f, "TOPLEFT", 0, -AT.under * U }, { "BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0 })
    resize()
    for _, p in ipairs(parts) do
        if p.whole(f) then
            p.on = true
            p.dress(f)
        end
    end
    follow(f)
    paint()
end

local function whole(f)
    local info = f.HouseInfoContent
    local content = info and info.ContentFrame
    if not (content and content.TabSystem and content.UpdateTabs and info.HouseFinderButton and info.DashboardNoHousesFrame) then return false end
    for _, key in ipairs(TABS) do if not f[key] then return false end end
    return f.TitleContainer and f.houseInfoTab and f.activeTab and f.UpdateSizeToContent and f.HouseDropdown and f.HouseDropdown.Dropdown and f.CollectionContent and true or false
end

local function settle()
    local f = dashboard()
    if not wanted then return away() end
    if not (f and whole(f)) then return end
    if not Daylight.Run(dress, f) then away() end
end

-- The window f stands in PenUltimate UI's look, or no more.
function Housing.Stand(_, now)
    wanted = now
    if InCombatLockdown() then return Daylight.AfterCombat(settle, "windowhousing") end
    settle()
end
