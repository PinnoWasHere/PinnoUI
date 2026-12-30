-- The Mounts page of retail's collections window (WindowCollections.lua) as Study 078 draws it.
--
-- - Left pane: the search and the filter in one row over the list. A row has its icon in an ink edge, its name, and the kind of mount under it.
--   The picked row stands on a leaning plate in the class color. One not collected yet is gray under dots, and the mount you ride has a rim in
--   the class color.
-- - Right: the picked mount's icon on a leaning frame, its name and where it comes from, over the game's model.
-- - Foot: the mount equipment, the game's flight style button, Random favorite and Mount.
-- - Beside the window's title: how many you have.
--
-- The game keeps every word, picture, model and click. A list lays out its rows itself: only their height and distance are PinnoUI's.

local _, ns = ...
local Collections = ns.WindowCollections
if not Collections then return end

local Daylight, Style, Render, Passage, Media = ns.Daylight, ns.Style, ns.Render, ns.Passage, ns.Media
local Game, page, C = ns.GamePage, Collections.page, Style.COMIC
local U, hang, undo, place = Game.U, Game.Hang, page.undo, page.Place

-- In reference px (Study 078). left: the left pane's width. row: the first one's place, their size and step, the room over the first for its
-- star, and in a row the icon's place and size and its picture's, the words' place and end, and how far each line's middle is from the row's.
-- info: the leaning icon's place, size and lean, the words' place, and how far they end from the window's right.
local AT = { left = 352, line = 4, dots = 300,
    search = { 23, 72, 198, 26 }, filter = { 243, 72, 84, 26 },
    row = { x = 14, y = 119, wide = 318, high = 60, gap = 8, over = 9, lean = 9, icon = 14, size = 50, picture = 42, text = 78, pad = 10, name = 10, kind = 11,
        star = 30, dot = 3.5, rim = 2 },
    scroll = { x = 334, y = 115, wide = 9, foot = 14 },
    info = { x = 382, y = 77, icon = 58, lean = 0.2, text = 462, name = 98, source = 118, pad = 28 },
    foot = { mid = 30, gear = { 20, 42, 34 }, words = 74, wordsEnd = 340, flight = { 372, 32 }, flightWide = 116, random = { 544, 206, 32 }, mount = { 154, 126 } } }

local made = {}                                     -- PinnoUI's pieces, by the frame they are on

-- What a page with such a list lays it out with (WindowWardrobe.lua). Of: PinnoUI's pieces on region r. Read only.
local Journals = { Of = function(r) return made[r] end, AT = AT }
Collections.Journals = Journals

-- == The list on the left ==

local function light(b)
    local o, v = made[b], ns.Windows.Values()
    if not (o.on and v) then return end
    local lit, picked = Passage.Lit(o), Passage.Lit(o.pick)
    Render.Paint(o.wash, v.hover.color, v.hover.alpha * lit * (1 - picked))
    if picked > 0 then
        local R, px = AT.row, ns.Geometry.Px(b, 1)
        Render.CellPaint(o.cell, R.wide * U / px, R.high * U / px, R.lean * U / px, "plate", { color = v.tab.color, alpha = v.tab.alpha * picked },
            { color = C.ink, alpha = picked, size = C.button.line })
    else
        Render.CellAway(o.cell)
    end
    local word = Style.Letters(v.tab.color)
    Render.TextColor(o.name, Style.Toward(o.has and (o.ink or v.controlText.color) or v.quietText.color, word, picked), 1)
    Render.TextColor(o.kind, Style.Toward(o.has and Style.TRACKER.quiet or v.quietText.color, word, picked), 1)
end

-- Row b as the game has just filled it. has: it is yours, rim: its icon's color or nil, kind: its second line or nil, picked: it is the one
-- shown. key: what it shows, so a row handed to another changes at once. ink: its name's color (nil: the windows').
local function paintRow(b, has, rim, kind, picked, key, ink)
    local o, R = made[b], AT.row
    local fresh = o.key ~= key
    o.key, o.has, o.ink = key, has, ink
    Render.Face(o.name, Media.WindowFile("strong"), 17 * U)
    Render.Face(o.kind, Media.WindowFile("body"), 15 * U)
    local wide = (R.wide - o.from - R.pad) * U
    o.name:SetWidth(wide)

    -- A name of two lines has no room for the second line's words.

    local one = kind and o.name:GetUnboundedStringWidth() <= wide
    o.kind:SetText(one and kind or "")
    o.name:ClearAllPoints()
    o.name:SetPoint("LEFT", b, "LEFT", o.from * U, one and R.name * U or 0)
    Render.Paint(o.well, C.ink, 1)
    Render.Paint(o.rim, rim or C.ink, 1)
    Render.Paint(o.dots, C.ink, 0.4)
    o.dots:SetShown(not has)
    if not has then o.icon:SetAlpha(0.6) end
    local function draw() light(b) end
    Passage.Light(o, o.hot == true, draw, fresh)
    Passage.Light(o.pick, picked, draw, fresh)
    light(b)
end

-- The game's rows name their pieces in three ways: a set's icon, with its star, has a frame of its own, and a pet's star is on its drag button.
local function makeRow(b)
    local R, at = AT.row, b.IconFrame or b.dragButton
    local o = { icon = b.icon or at.Icon, drag = b.DragButton or b.dragButton or at, star = b.favorite or at.Favorite or at.favorite, name = b.name or b.Name, pick = {}, cell = Render.Cell(b, "BACKGROUND", 2), wash = Render.Solid(b, "BACKGROUND", 1), well = Render.Solid(b, "BACKGROUND", 5),
        rim = Render.Solid(b, "BACKGROUND", 6), dots = Render.Solid(b, "ARTWORK", 1), kind = Render.Text(b) }
    local E, size = Media.COMIC.evenDots, R.picture
    local inset, top = (R.size - size) / 2, (R.high - R.size) / 2
    o.cell.box:SetAllPoints(b)
    o.wash:SetAllPoints(b)
    hang(o.well, b, R.icon, top, R.size, R.size)
    hang(o.rim, b, R.icon + inset - R.rim, top + inset - R.rim, size + 2 * R.rim, size + 2 * R.rim)
    hang(o.dots, b, R.icon + inset, top + inset, size, size)
    o.dots:SetTexture(E.file, "REPEAT", "REPEAT")
    o.dots:SetTexCoord(0, size / (E.cols * R.dot), 0, size / (E.rows * R.dot))
    made[b] = o
    local function hot(is)
        return function()
            o.hot = is
            if o.on then Passage.Light(o, is, function() light(b) end) end
        end
    end
    for _, part in ipairs({ b, o.drag }) do
        part:HookScript("OnEnter", hot(true))
        part:HookScript("OnLeave", hot(false))
    end
    return o
end

-- Dresses row b of a list. gone: the game's pictures on it that have no place in the drawing. from: where its words start (nil: AT.row.text).
local function dressRow(b, gone, from)
    local o, R = made[b] or makeRow(b), AT.row
    if o.on then return end
    o.on, o.from = true, from or R.text
    o.kind:SetPoint("LEFT", b, "LEFT", o.from * U, -R.kind * U)
    local shows = { o.wash, o.well, o.rim, o.kind }
    for _, t in ipairs(shows) do t:Show() end
    undo[#undo + 1] = function()
        o.on, o.key = false, nil
        for _, t in ipairs(shows) do t:Hide() end
        o.dots:Hide()
        Render.CellAway(o.cell)
        Passage.Forget(o)
        Passage.Forget(o.pick)
    end
    for _, t in ipairs(gone) do page.Fade(t) end
    local icon, drag, name = o.icon, o.drag, o.name
    local crop = { icon:GetTexCoord() }
    icon:SetTexCoord(unpack(Render.ICON_CROP))
    undo[#undo + 1] = function() icon:SetTexCoord(unpack(crop)) end
    place(icon, R.picture, R.picture, "CENTER", b, "LEFT", (R.icon + R.size / 2) * U, 0)
    place(drag, R.size, R.size, "CENTER", icon, "CENTER", 0, 0)
    page.Clear(drag, { [icon] = true, [o.star] = true })
    place(o.star, R.star, R.star, "CENTER", b, "TOPLEFT", (R.icon + 2) * U, -(R.high - R.size) / 2 * U)
    page.Face(name, Media.WindowFile("strong"), 17, "LEFT")
    place(name, nil, nil, "LEFT", b, "LEFT", o.from * U, 0)
end

-- The Skins' own light and picked fill on a row PinnoUI has dressed.
Daylight.Controls.GameRows(function(b, theirs)
    local o = made[b]
    if not (o and o.on and theirs) or o.skin == theirs then return end
    o.skin = theirs
    for _, t in pairs({ theirs.wash, theirs.fill }) do t:Hide() end
    undo[#undo + 1] = function()
        o.skin = nil
        for _, t in pairs({ theirs.wash, theirs.fill }) do t:Show() end
    end
end)

-- They make dark letters light again, with a shadow. A picked row's are dark on a light class color.
Daylight.Controls.GameInk(function(b)
    local o = made[b]
    if not (o and o.pick and o.on) then return end
    for _, fs in ipairs({ o.name, o.kind }) do fs:SetShadowOffset(0, 0) end
    light(b)
end)

local function paintBar(o, share)
    o.light = share
    ns.WindowControls.Paint("scroll", o, ns.WindowControls.Look(ns.Windows.Values()))
end

-- List box of page r at the drawing's row height and its scrollbar, on a pane from top reference px down. template: its rows' in the game.
-- Gives back what lays its rows again.
local function list(f, r, box, bar, template, top)
    local R, S, foot = AT.row, AT.scroll, Collections.AT.foot + Collections.AT.rule
    local o = made[r]
    if not o then
        o = { pane = Render.Solid(r, "BACKGROUND", -6), line = Render.Solid(r, "BACKGROUND", -5) }
        for _, t in ipairs({ o.pane, o.line }) do t:SetPoint("TOP", f, "TOP", 0, -top * U) end
        o.pane:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 5 * U, foot * U)
        o.pane:SetPoint("TOPRIGHT", f, "TOPLEFT", AT.left * U, -top * U)
        o.line:ClearAllPoints()
        o.line:SetPoint("TOPLEFT", o.pane, "TOPRIGHT", 0, 0)
        o.line:SetPoint("BOTTOMLEFT", o.pane, "BOTTOMRIGHT", 0, 0)
        o.line:SetWidth(AT.line * U)
        o.bar = ns.WindowControls.Record(bar)
        o.bar.d = { kind = "scroll", thumb = bar:GetThumb() }
        made[r] = o
        for name, is in pairs({ OnEnter = true, OnLeave = false }) do
            o.bar.d.thumb:HookScript(name, function()
                if Collections.On() then Passage.Light(o.bar, is, function(_, share) paintBar(o.bar, share) end) end
            end)
        end
    end
    o.pane:Show()
    o.line:Show()
    undo[#undo + 1] = function()
        o.pane:Hide()
        o.line:Hide()
        Passage.Forget(o.bar)
        for _, t in ipairs({ o.bar.ground, o.bar.handle }) do t:Hide() end
    end
    page.Points(box, { "TOPLEFT", f, "TOPLEFT", R.x * U, -(R.y - R.over) * U }, { "BOTTOMRIGHT", f, "BOTTOMLEFT", (R.x + R.wide) * U, (foot + 2) * U })
    page.Points(bar, { "TOPLEFT", f, "TOPLEFT", S.x * U, -S.y * U }, { "BOTTOMRIGHT", f, "BOTTOMLEFT", (S.x + S.wide) * U, (foot + S.foot) * U })
    for _, key in ipairs({ "Back", "Forward" }) do if bar[key] then page.Fade(bar[key]) end end
    page.Clear(bar.Track)
    page.Clear(o.bar.d.thumb)
    local view = box:GetView()
    local was, extent = view:GetPadding(), C_XMLUtil.GetTemplateInfo(template).height
    local function relay() if box:HasDataProvider() then box:Rebuild(ScrollBoxConstants.RetainScrollPosition) end end
    view:SetPadding(R.over * U, 0, 0, 0, R.gap * U)
    view:SetElementExtent(R.high * U)
    undo[#undo + 1] = function()
        view.padding = was
        view:SetElementExtent(extent)
        relay()
    end
    return relay
end

local function paintList(r, v)
    local o = made[r]
    Render.Paint(o.pane, v.side.color, v.side.alpha)
    Render.Paint(o.line, C.ink, 1)
    paintBar(o.bar, Passage.Lit(o.bar))
end

Journals.List, Journals.PaintList, Journals.Dress, Journals.Row = list, paintList, dressRow, paintRow

-- == Mounts ==

-- What a mount's type number says it does (C_MountJournal.GetMountInfoExtraByID), in the words of the game's own filter. A number that is
-- not here gets no word.
local KIND = { MOUNT_JOURNAL_FILTER_GROUND = { 230, 241, 284 }, MOUNT_JOURNAL_FILTER_FLYING = { 242, 247, 248, 398, 407, 436 },
    MOUNT_JOURNAL_FILTER_AQUATIC = { 231, 232, 254 }, MOUNT_JOURNAL_FILTER_DRAGONRIDING = { 402, 424, 444 } }
local kindOf = {}
for word, types in pairs(KIND) do for _, n in ipairs(types) do kindOf[n] = word end end

local Mounts = { dots = AT.dots }
Collections.Add("MountJournal", Mounts)

function Mounts.whole(r)
    local d, foot, random = r.MountDisplay, r.BottomLeftInset, r.SummonRandomFavoriteSpellFrame
    return r.ScrollBox and r.ScrollBox:GetView() and r.ScrollBar and r.searchBox and r.FilterDropdown and r.MountCount and r.MountButton and r.LeftInset and r.RightInset
        and d and d.InfoButton and d.ModelScene and foot and foot.SlotButton and foot.SlotLabel and foot.SlotRequirementLabel and random and random.Button and true or false
end

local function mountRow(b)
    if not (Mounts.on and b.mountID) then return end
    dressRow(b, { b.background, b.selectedTexture, b:GetHighlightTexture(), b.factionIcon, b.iconBorder, b.newGlow, b.SteadyFlightLabel })
    local has = select(11, C_MountJournal.GetMountInfoByID(b.mountID)) == true
    local word = b.SteadyFlightLabel:IsShown() and b.SteadyFlightLabel:GetText() or rawget(_G, kindOf[select(5, C_MountJournal.GetMountInfoExtraByID(b.mountID))] or "")
    local v = ns.Windows.Values()
    paintRow(b, has, b.active and v and v.tab.color or nil, word, b.selected == true, b.mountID)
end

-- Words s in one color: the game's codes go.
function Journals.Plain(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function bare(fs)
    local s = fs:GetText()
    if s then fs:SetText(Journals.Plain(s)) end
end

local function info(f, d)
    local I, b = AT.info, d.InfoButton
    local o = made[b]
    if not o then
        o = { cell = Render.Cell(b, "BACKGROUND", 1) }
        hang(o.cell.box, f, I.x, I.y, I.icon, I.icon)
        made[b] = o
    end
    local wide = Collections.AT.wide - I.text - I.pad
    place(b.Icon, nil, nil, "CENTER", o.cell.box, "CENTER", 0, 0)
    local px = ns.Geometry.Px(b, 1)
    local side = I.icon * U / px
    Render.LeanIcon(o.cell, b.Icon, side, side, side * I.lean, 5)
    undo[#undo + 1] = function() Render.LeanIconAway(o.cell, b.Icon) end
    page.Face(b.Name, Media.FontFile(Style.TYPE.title.font), 28, "LEFT")
    place(b.Name, wide, 34, "LEFT", f, "TOPLEFT", I.text * U, -I.name * U)
    page.Face(b.Source, Media.WindowFile("body"), 16, "LEFT")
    place(b.Source, nil, nil, "TOPLEFT", f, "TOPLEFT", I.text * U, -I.source * U)
    page.Face(b.Lore, Media.WindowFile("body"), 16, "LEFT")
    place(b.Lore, nil, nil, "TOPLEFT", b.Source, "BOTTOMLEFT", 0, -6 * U)
    for _, fs in ipairs({ b.Source, b.Lore }) do fs:SetWidth(wide * U) end
end

local function equipment(f, r)
    local F, foot = AT.foot, r.BottomLeftInset
    local b = foot.SlotButton
    page.Points(foot, { "TOPLEFT", f, "BOTTOMLEFT", 0, Collections.AT.foot * U }, { "BOTTOMRIGHT", f, "BOTTOMLEFT", AT.left * U, 0 })
    page.Clear(foot)
    if foot.NineSlice then page.Fade(foot.NineSlice) end
    page.Clear(b, { [b.ItemIcon] = true })
    place(b, F.gear[2], F.gear[2], "LEFT", f, "BOTTOMLEFT", F.gear[1] * U, F.mid * U)
    place(b.ItemIcon, F.gear[3], F.gear[3], "CENTER", b, "CENTER", 0, 0)
    local crop = { b.ItemIcon:GetTexCoord() }
    b.ItemIcon:SetTexCoord(unpack(Render.ICON_CROP))
    undo[#undo + 1] = function() b.ItemIcon:SetTexCoord(unpack(crop)) end
    local o = made[b]
    if not o then
        o = { edge = Render.Solid(b, "BACKGROUND", 2), well = Render.Solid(b, "BACKGROUND", 3) }
        o.edge:SetAllPoints(b)
        hang(o.well, b, 3, 3, F.gear[2] - 6, F.gear[2] - 6)
        made[b] = o
    end
    o.edge:Show()
    o.well:Show()
    undo[#undo + 1] = function()
        o.edge:Hide()
        o.well:Hide()
    end
    page.Face(foot.SlotLabel, Media.WindowFile("body"), 16, "LEFT")
    place(foot.SlotLabel, F.wordsEnd - F.words, 44, "LEFT", f, "BOTTOMLEFT", F.words * U, F.mid * U)
    page.Face(foot.SlotRequirementLabel, Media.WindowFile("body"), 16, "LEFT")
    place(foot.SlotRequirementLabel, F.wordsEnd - F.gear[1], 44, "LEFT", f, "BOTTOMLEFT", F.gear[1] * U, F.mid * U)
end

-- The game's flight style button has no place in the drawing. It stands in the foot between the equipment and Random favorite.
local function flight(f, b)
    if not b then return end
    local F, words = AT.foot, nil
    for _, r in ipairs({ b:GetRegions() }) do if r:GetObjectType() == "FontString" then words = r end end
    place(b, F.flight[2], F.flight[2], "LEFT", f, "BOTTOMLEFT", F.flight[1] * U, F.mid * U)
    if b.Border then page.Fade(b.Border) end
    if not words then return end
    page.Face(words, Media.WindowFile("body"), 15, "LEFT")
    place(words, nil, nil, "LEFT", b, "RIGHT", 10 * U, 0)
    words:SetWidth(F.flightWide * U)
end

-- The game's spell button r in the foot as a leaning plate with the words of the drawing on it. at: its left, width and height.
local function spell(f, r, at, words)
    local b = r.Button
    place(r, at[2], at[3], "LEFT", f, "BOTTOMLEFT", at[1] * U, Collections.AT.pages.mid * U)
    place(b, at[2], at[3], "TOPLEFT", r, "TOPLEFT", 0, 0)
    page.Fade(r.Label)
    page.Clear(b)
    if b.Cooldown then page.Fade(b.Cooldown) end
    local o = made[r]
    if not o then
        o = Game.Plate(b, at[2], at[3])
        made[r] = o
    end
    o.Say(words, 17)
    o.f:Show()
    undo[#undo + 1] = function() o.f:Hide() end
end

local function paintSpell(r) made[r].paint(nil, Passage.Lit(made[r])) end

Journals.Spell, Journals.PaintSpell = spell, paintSpell

local followed = false

function Mounts.dress(f, r)
    local d = r.MountDisplay
    Collections.Search(f, r.searchBox, AT.search)
    Collections.Dropdown(f, r.FilterDropdown, AT.filter)
    local relay = list(f, r, r.ScrollBox, r.ScrollBar, "MountListButtonTemplate", Collections.AT.head + Collections.AT.rule)
    for _, key in ipairs({ "LeftInset", "RightInset", "MountCount" }) do page.Fade(r[key]) end
    page.Points(d, { "TOPLEFT", f, "TOPLEFT", (AT.left + AT.line) * U, -(Collections.AT.head + Collections.AT.rule) * U },
        { "BOTTOMRIGHT", f, "BOTTOMRIGHT", -5 * U, (Collections.AT.foot + Collections.AT.rule) * U })
    page.Clear(d)
    if d.ShadowOverlay then page.Clear(d.ShadowOverlay) end
    info(f, d)
    local toggle = d.ModelScene.TogglePlayer
    if toggle and toggle.TogglePlayerText then page.Face(toggle.TogglePlayerText, Media.WindowFile("body"), 15) end
    equipment(f, r)
    flight(f, r.ToggleDynamicFlightFlyoutButton)
    spell(f, r.SummonRandomFavoriteSpellFrame, AT.foot.random, "Random favorite")
    Collections.Button(f, r.MountButton, nil, AT.foot.mount[1], true, AT.foot.mount[2])
    if not followed then
        followed = true
        hooksecurefunc("MountJournal_InitMountButton", mountRow)
        hooksecurefunc(r.MountCount.Count, "SetText", Collections.Follow)
        hooksecurefunc("MountJournal_UpdateMountDisplay", function() if Mounts.on then bare(d.InfoButton.Source) end end)
        hooksecurefunc("MountJournal_UpdateEquipmentPalette", function() if Mounts.on then Mounts.gear() end end)
    end
    bare(d.InfoButton.Source)
    relay()
end

-- The words of the equipment: quiet, or an item's own color.
function Mounts.gear()
    local foot = MountJournal.BottomLeftInset
    Render.TextColor(foot.SlotRequirementLabel, Style.TRACKER.quiet, 1)
    if not foot.SlotButton.ItemBorder:IsShown() then Render.TextColor(foot.SlotLabel, Style.TRACKER.quiet, 1) end
end

function Mounts.paint(v)
    local r = MountJournal
    local b, slot = r.MountDisplay.InfoButton, made[r.BottomLeftInset.SlotButton]
    paintList(r, v)
    Render.TextColor(b.Name, v.controlText.color, 1)
    Render.TextColor(b.Source, Style.TRACKER.quiet, 1)
    Render.TextColor(b.Lore, Style.TRACKER.quiet, 1)
    Render.Paint(slot.edge, C.ink, 1)
    Render.Paint(slot.well, v.search.color, 1)
    Mounts.gear()
    paintSpell(r.SummonRandomFavoriteSpellFrame)
    made[r.MountButton] = made[r.MountButton] or Collections.Of(r.MountButton)
    made[r.MountButton].paint()
    local text = r.MountDisplay.ModelScene.TogglePlayer
    if text and text.TogglePlayerText then Render.TextColor(text.TogglePlayerText, v.controlText.color, 1) end
    r.ScrollBox:ForEachFrame(mountRow)
end

function Mounts.line()
    local n = MountJournal.MountCount.Count:GetText()
    return n and n .. " " .. (rawget(_G, "COLLECTED") or "Collected"):lower() or nil
end
