-- Retail's collections window (the game's CollectionsJournal) in the look of Daylight UI's windows, as Study 078 draws it. Shells.lua draws its
-- box and its title's tag and says when it stands in PenUltimate UI's look (Collections.Stand).
--
-- - Every page: a header strip with the window's tabs in it, and a foot strip. WindowControls.lua draws a tab's plate. A page with no drawing
--   of its own keeps the game's layout, under the header.
-- - Its pages with a file of their own (WindowJournals.lua, WindowWardrobe.lua) come in through Collections.Add and lay out with the pieces of Collections.
-- - Toy Box: how many toys there are on a bar, the search and the filter in one row, a card for each toy, and Back and Next in the foot.
-- - A toy's card: its icon in its quality's color, its name beside it, and a line in the class color round both under the pointer. One not
--   collected yet is gray under dots.
--
-- The game keeps every word, number, icon and click, and its star on a favorite. A toy's button is secure, so nothing is placed in a fight,
-- and none of the game's own functions is called from here: a toy whose number PenUltimate UI's code wrote could not be used.

local _, ns = ...
if not ns.ready or not ns.Daylight.Retail() then return end

local Daylight, Style, Render, Passage, Media = ns.Daylight, ns.Style, ns.Render, ns.Passage, ns.Media
local Game, C = ns.GamePage, Style.COMIC
local U, hang = Game.U, Game.Hang

local Collections = {}
ns.WindowCollections = Collections
Game.Add("CollectionsJournal", Collections)

-- In reference px (Study 078). under: how far a page with no drawing goes down for the header. toys: the first card's place, the cards' height
-- and step, an icon's place and size in its card and its picture's, and the name's distance and end.
local HEAD = Game.HEAD
local AT = { wide = 920, high = 800, head = HEAD.head, rule = HEAD.rule, foot = 56, dots = 132, under = 34,
    top = { bar = { 25, 74, 270, 22 }, search = { 536, 72, 216, 26 }, filter = { 776, 72, 120, 26 } },
    toys = { x = 24, y = 121, gap = 12, high = 86, step = 99, icon = 62, inset = 12, picture = 52, name = 14, pad = 10, star = 30, dot = 3.5 },
    pages = { mid = 28, back = 252, next = 134, wide = 104, high = 32 } }
local CARD = (AT.wide - 2 * AT.toys.x - 2 * AT.toys.gap) / 3

local TOYS = 18                                     -- toys on a page of the game's
local TABS = { "MountsTab", "PetsTab", "ToysTab", "HeirloomsTab", "WardrobeTab", "WarbandScenesTab" }
local PAGES = { "MountJournal", "PetJournal", "ToyBox", "HeirloomsJournal", "WardrobeCollectionFrame", "WarbandSceneJournal" }

local page = Game.New()
Collections.page, Collections.AT = page, AT
local undo = page.undo
local on, wanted = false, false
local font                                          -- the windows' font it was dressed in
local made = {}                                     -- PenUltimate UI's pieces, by the frame they are on
local shown                                         -- whether its opening is followed
local drawn = {}                                    -- the pages with a file of their own, by the name of the game's frame
local titled                                        -- its title on its tag (Windows.lua), while it has one

-- Page p of the game's frame of that name, dressed as it is first opened: whole(frame) says whether it has every piece p asks for,
-- dress(window, frame) lays it out, paint(v) colors it, line() gives the words beside the title, and dots its dots' size (nil: the window's).
function Collections.Add(name, p) drawn[name] = p end

-- The drawn page that is open, or nil.
local function open()
    for name, p in pairs(drawn) do
        local r = rawget(_G, name)
        if p.on and r and r:IsShown() then return p end
    end
end

-- The words beside the title and the dots' size follow the open page.
function Collections.Follow()
    if not (on and titled) then return end
    local p = open()
    page.Dots(p and p.dots or AT.dots)
    ns.Windows.Kit.Beside.Say(rawget(_G, "CollectionsJournal"), titled, p and p.line and p.line() or nil)
end

-- t: the window's title as it stands on its tag, nil: on none.
function Collections.Titled(t)
    if titled and not t then ns.Windows.Kit.Beside.Away(rawget(_G, "CollectionsJournal")) end
    titled = t and t.on and t or nil
    Daylight.Run(Collections.Follow)
end

local function journal() return rawget(_G, "CollectionsJournal") end

-- == The header's tabs ==

-- The game hangs the Appearances tab again each time the window opens.
local function relayTabs()
    local f = journal()
    if not on or InCombatLockdown() then return end
    Game.LayTabs(f, TABS, function(b, ...)
        b:ClearAllPoints()
        b:SetPoint(...)
    end)
end

-- == A toy ==

local function light(b, share)
    local o, v = made[b], ns.Windows.Values()
    if not v then return end
    local rest = o.has and v.strip.color or Style.Mix(v.body.color, v.strip.color, 0.4)
    local fill = Style.Toward(rest, v.stripHead.color, share * 0.5)
    Render.Paint(o.fill, fill, 1)
    Render.Paint(o.ring, Style.Toward(fill, v.tab.color, share), 1)
end

local function lit(b)
    if on then Passage.Light(made[b], made[b].hot == true, function(_, share) light(b, share) end) end
end

-- Toy b as the game has just filled it.
local function paintToy(b)
    local o, v = made[b], ns.Windows.Values()
    if not (on and v) then return end
    o.has = not b.iconTextureUncollected:IsShown()
    local info = (b.itemID or -1) ~= -1 and { C_ToyBox.GetToyInfo(b.itemID) } or {}      -- -1: the page has no toy here
    Render.Paint(o.edge, C.ink, 1)
    Render.Paint(o.well, C.ink, 1)
    Render.Paint(o.rim, o.has and Style.QUALITY[info[6]] or C.ink, 1)
    Render.Paint(o.dots, C.ink, 0.45)
    o.dots:SetShown(not o.has)
    Render.TextColor(b.name, o.has and v.controlText.color or v.quietText.color, 1)
    light(b, Passage.Lit(o))
end

local function makeToy(b)
    local T = AT.toys
    local o = {}
    for i, key in ipairs({ "edge", "ring", "fill", "well", "rim" }) do o[key] = Render.Solid(b, "BACKGROUND", i) end
    o.dots = Render.Solid(b, "ARTWORK", 1)
    o.dots:SetTexture(Media.COMIC.evenDots.file, "REPEAT", "REPEAT")
    o.dots:SetTexCoord(0, T.picture / (Media.COMIC.evenDots.cols * T.dot), 0, T.picture / (Media.COMIC.evenDots.rows * T.dot))
    local x = -T.inset
    hang(o.edge, b, x - AT.rule, x - AT.rule, CARD + 2 * AT.rule, T.high + 2 * AT.rule)
    hang(o.ring, b, x, x, CARD, T.high)
    hang(o.fill, b, x + 2, x + 2, CARD - 4, T.high - 4)
    hang(o.well, b, 0, 0, T.icon, T.icon)
    hang(o.rim, b, 3, 3, T.icon - 6, T.icon - 6)
    hang(o.dots, b, (T.icon - T.picture) / 2, (T.icon - T.picture) / 2, T.picture, T.picture)
    made[b] = o
    b:HookScript("OnEnter", function() o.hot = true lit(b) end)
    b:HookScript("OnLeave", function() o.hot = false lit(b) end)
    b:HookScript("OnHide", function()
        o.hot = false
        Passage.Forget(o)
    end)
    hooksecurefunc(b.name, "SetText", function() paintToy(b) end)      -- the last of what the game fills a toy with
end

local function toy(f, b, i)
    local T = AT.toys
    if not made[b] then makeToy(b) end
    local o, col, row = made[b], (i - 1) % 3, math.floor((i - 1) / 3)
    local pieces = { o.edge, o.ring, o.fill, o.well, o.rim }
    for _, t in ipairs(pieces) do t:Show() end
    undo[#undo + 1] = function()
        for _, t in ipairs(pieces) do t:Hide() end
        o.dots:Hide()
        Passage.Forget(o)
    end
    page.Place(b, T.icon, T.icon, "TOPLEFT", f, "TOPLEFT", (T.x + col * (CARD + T.gap) + T.inset) * U, -(T.y + row * T.step + T.inset) * U)
    local l, r, t, m = b:GetHitRectInsets()
    b:SetHitRectInsets(-T.inset * U, -(CARD - T.icon - T.inset) * U, -T.inset * U, -T.inset * U)
    undo[#undo + 1] = function() b:SetHitRectInsets(l, r, t, m) end

    for _, icon in ipairs({ b.iconTexture, b.iconTextureUncollected }) do
        local crop, alpha = { icon:GetTexCoord() }, icon:GetAlpha()
        icon:SetTexCoord(unpack(Render.ICON_CROP))
        undo[#undo + 1] = function()
            icon:SetTexCoord(unpack(crop))
            icon:SetAlpha(alpha)
        end
        page.Place(icon, T.picture, T.picture, "CENTER", b, "CENTER", 0, 0)
    end
    b.iconTextureUncollected:SetAlpha(0.6)
    for _, key in ipairs({ "slotFrameCollected", "slotFrameUncollected", "slotFrameUncollectedInnerGlow", "HighlightTexture" }) do page.Blank(b[key]) end
    page.Blank(b:GetPushedTexture())
    page.Blank(b:GetCheckedTexture())
    page.Points(b.cooldown, { "TOPLEFT", b.iconTexture, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", b.iconTexture, "BOTTOMRIGHT", 0, 0 })
    page.Place(b.cooldownWrapper.slotFavorite, T.star, T.star, "CENTER", b, "TOPLEFT", 2 * U, -2 * U)

    page.Face(b.name, Media.WindowFile("strong"), 17, "LEFT")
    page.Place(b.name, nil, nil, "LEFT", b, "RIGHT", T.name * U, 0)
    b.name:SetWidth((CARD - T.icon - T.inset - T.name - T.pad) * U)
    page.Face(b.new, Media.FontFile(Style.TYPE.title.font), 15)
    Render.TextColor(b.new, C.gold, 1)
    paintToy(b)
end

-- == The foot ==

-- Button b, wide reference px, in the foot with its right side x from the window's, with word s on it (nil: its own).
local function turn(f, b, s, x, main, wide)
    page.Button(b, wide or AT.pages.wide, AT.pages.high, s, main, 17, "LEFT", f, "BOTTOMRIGHT", -x * U, AT.pages.mid * U)
end
Collections.Button = turn

local function paging(f, p)
    page.Face(p.PageText, Media.FontFile(Style.TYPE.title.font), 17, "CENTER")
    page.Place(p.PageText, nil, nil, "CENTER", f, "BOTTOM", 0, AT.pages.mid * U)
    turn(f, p.PrevPageButton, rawget(_G, "BACK") or "Back", AT.pages.back)
    turn(f, p.NextPageButton, rawget(_G, "NEXT") or "Next", AT.pages.next, true)
end

local function paintPaging(p, v)
    Render.TextColor(p.PageText, v.controlText.color, 1)
    page.PaintButton(p.PrevPageButton)
    page.PaintButton(p.NextPageButton)
end
Collections.Paging, Collections.PaintPaging = paging, paintPaging

-- == Toy Box ==

local Toys = {}
Collections.Add("ToyBox", Toys)

function Toys.whole(box)
    if not (box.progressBar and box.searchBox and box.FilterDropdown and box.iconsFrame and box.PagingFrame) then return false end
    for i = 1, TOYS do
        local b = box.iconsFrame["spellButton" .. i]
        if not (b and b.name and b.iconTexture and b.iconTextureUncollected and b.cooldown and b.cooldownWrapper) then return false end
    end
    return true
end

function Toys.dress(f, box)
    local bar, icons = box.progressBar, box.iconsFrame
    page.Clear(bar, { [bar:GetStatusBarTexture()] = true })
    page.Put(f, bar, AT.top.bar)
    page.Bar(bar, bar.text)
    page.Search(f, box.searchBox, AT.top.search)
    page.Dropdown(f, box.FilterDropdown, AT.top.filter)
    page.Clear(icons)
    page.Points(icons, { "TOPLEFT", f, "TOPLEFT", 0, -(AT.head + AT.rule) * U }, { "BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, (AT.foot + AT.rule) * U })
    for i = 1, TOYS do toy(f, icons["spellButton" .. i], i) end
    paging(f, box.PagingFrame)
end

function Toys.paint(v)
    local box = ToyBox
    page.PaintBar(box.progressBar, v)
    paintPaging(box.PagingFrame, v)
    for i = 1, TOYS do paintToy(box.iconsFrame["spellButton" .. i]) end
end

-- == On and off ==

local function paint()
    local v = ns.Windows.Values()
    if not (on and v) then return end
    page.PaintGround(v)
    for _, p in pairs(drawn) do if p.on then p.paint(v) end end
end

local function away()
    if not on then return end
    on = false
    for _, p in pairs(drawn) do p.on = false end
    page.Back()
end

-- The game's page r, as it opens. One opened in a fight waits for its end.
local function openPage(r, p)
    if not on or p.on or not r:IsVisible() then return end
    if InCombatLockdown() then return Daylight.AfterCombat(function() openPage(r, p) end, p) end
    if not p.whole(r) then return end
    local function lay()
        local f = journal()
        p.on = true
        page.Points(r, { "TOPLEFT", f, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0 })
        p.dress(f, r)
        p.paint(ns.Windows.Values())
    end
    if not Daylight.Run(lay) then return away() end
    Collections.Follow()
end

local function dress(f)
    local file = Media.WindowFile("strong")
    if on and font == file then return paint() end
    away()
    on, font = true, file
    local w, h = f:GetSize()
    f:SetSize(AT.wide * U, AT.high * U)
    undo[#undo + 1] = function() f:SetSize(w, h) end
    page.Ground(f, AT)
    Game.LayTabs(f, TABS, function(b, ...) page.Place(b, nil, nil, ...) end)
    page.Place(f.CloseButton, nil, nil, "CENTER", f, "TOPRIGHT", -HEAD.close[1] * U, -HEAD.close[2] * U)
    for _, name in ipairs(PAGES) do
        local r, p = rawget(_G, name), drawn[name]
        if r then page.Points(r, { "TOPLEFT", f, "TOPLEFT", 0, -AT.under * U }, { "BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0 }) end
        if r and p and not shown then r:HookScript("OnShow", function() openPage(r, p) end) end
    end
    if not shown then
        shown = true
        f:HookScript("OnShow", relayTabs)
        hooksecurefunc("CollectionsJournal_UpdateSelectedTab", Collections.Follow)
    end
    paint()
    Collections.Follow()
    for name, p in pairs(drawn) do
        local r = rawget(_G, name)
        if r then openPage(r, p) end
    end
end

local function settle()
    local f = journal()
    if not wanted then return away() end
    if not (f and f.ToysTab) then return end
    if not Daylight.Run(dress, f) then away() end
end

-- The window f stands in PenUltimate UI's look, or no more.
function Collections.Stand(_, now)
    wanted = now
    if InCombatLockdown() then return Daylight.AfterCombat(settle, "windowcollections") end
    settle()
end

-- Whether it is dressed now. Read only.
function Collections.On() return on end

-- PenUltimate UI's pieces on region r. Read only.
function Collections.Of(r) return made[r] end
