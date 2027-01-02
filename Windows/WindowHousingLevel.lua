-- The House level page of retail's housing dashboard, as Study 078 draws it: the house's name and address on the dark side of the neighborhood's
-- picture with its level on a star, its favor on a bar, nine of its levels in a row, and what the picked one gives as cards.
--
-- The game picks the levels and keeps every word, number and click. PenUltimate UI says "House level", "House favor", "At level" and "Teleport home".

local _, ns = ...
if not ns.ready or not ns.Daylight.Retail() then return end

local Style, Render, Geometry, Passage, Media = ns.Style, ns.Render, ns.Geometry, ns.Passage, ns.Media
local Game, Housing, C = ns.GamePage, ns.WindowHousing, Style.COMIC
local U, hang, page = Game.U, Game.Hang, Housing.page
local undo, place = page.undo, page.Place

local Level = {}
Housing.Level = Level
Housing.Add(Level)

-- In reference px from the window's top left (Study 078). banner: the picture, where its dark side ends at the top and foot, that side's opacity,
-- the lines, and the part of the game's picture that shows. star: its middle, its size and its number's. steps: Game.Steps. head: the picked level's
-- words, and the line under them. cards: the first one's place, the room they have, the most a row takes, and what stands between two. card: its
-- picture's place and size, where its words start and end, their middles and sizes, and the arrows from the old number to the new.
local AT = { banner = { y = 115, high = 196, top = 430, foot = 386, alpha = 0.94, line = 4, cut = 5, crop = { left = 0, right = 1, top = 0.36, bottom = 0.675 } },
    name = { 28, 149, 30, 345 }, address = { 28, 182, 16, 345 }, home = { 30, 213, 172, 34, 17 }, track = { 30, 277, 20 }, trackWord = { 60, 277, 16 },
    star = { 704, 213, 184, 92 }, tag = { 650, 123, 19 },
    favor = { 24, 342, 18 }, count = { 1012, 342, 18 }, bar = { 27, 359, 986, 20 },
    steps = { shown = 9, across = Housing.AT.wide, wide = 56, high = 40, y = 425, x = 60, room = 10, white = 3, size = 25, line = { 26, 10, 4 }, beyond = true,
        word = function(e) return e.info and e.info.isMax and e.Level:GetText() or e:GetLevel() end },
    head = { x = 24, y = 481, wide = 992, size = 18, rule = { 13, 3 } },
    cards = { x = 27, y = 507, wide = 986, high = 172, most = 80, across = 20, down = 12 },
    card = { icon = { 18, 54 }, words = 94, right = 14, name = { -14, 18 }, value = { 13, 21, 23 }, arrow = { gap = 14, apart = 11, wide = 6, tip = 5, high = 16, room = 44 } } }

local made = {}                                     -- PenUltimate UI's pieces, by the game's reward they are on
local pane                                          -- PenUltimate UI's own on the page
local followed = false
local steps = Game.Steps(page, AT.steps)

local function dashboard() return rawget(_G, "HousingDashboardFrame") end
local function level() return dashboard().HouseInfoContent.ContentFrame.HouseUpgradeFrame end
local function title() return Media.FontFile(Style.TYPE.title.font) end
local function strong() return Media.WindowFile("strong") end
local function body() return Media.WindowFile("body") end
local function soft() return Style.Mix(ns.Windows.Values().tab.color, C.white, 0.35) end

-- PenUltimate UI's pieces on reward or level r. Read only.
function Level.Of(r) return made[r] or steps.Of(r) end
function Level.Pane() return pane end
Level.AT = AT

-- == What a level gives ==

local ARROWS = 3

local function makeCard(r)
    local I, A, value = AT.card.icon, AT.card.arrow, r.ValueIncreaseReward
    local o = Game.Card(r)
    o.cell = Render.Cell(r, "BORDER", 0)
    o.cell.box:SetSize(I[2] * U, I[2] * U)
    o.cell.box:SetPoint("LEFT", r, "LEFT", I[1] * U, 0)
    o.icon = Render.Icon(r, "ARTWORK")
    o.at = CreateFrame("Frame", nil, value)
    o.at:SetSize(1, A.high * U)
    o.at:SetPoint("LEFT", value.OldValue, "RIGHT", A.gap * U, 0)
    o.arrows = {}
    for i = 1, 2 * ARROWS do o.arrows[i] = Render.Unsnapped(Render.Solid(o.at, "ARTWORK", 1)) end
    made[r] = o
    return o
end

local function dressCard(r, o)
    local K, value, object = AT.card, r.ValueIncreaseReward, r.ObjectReward.ObjectName
    o.on = true
    o.On(page)
    o.at:Show()
    undo[#undo + 1] = function()
        o.on = false
        o.icon:Hide()
        o.at:Hide()
        Render.CellAway(o.cell)
    end
    page.Fade(r.Background)
    page.Clear(r.PortraitFrame)
    page.Fade(value.Arrow)
    page.Blank(value.Divider)                           -- Daylight UI gives a line its own color, and with it an opacity
    place(r.PortraitFrame.ModelScene, K.icon[2] - 14, K.icon[2] - 14, "CENTER", o.cell.box, "CENTER", 0, 0)
    page.Face(value.ValueName, strong(), K.name[2], "LEFT")
    page.Points(value.ValueName, { "LEFT", r, "LEFT", K.words * U, -K.name[1] * U }, { "RIGHT", r, "RIGHT", -K.right * U, -K.name[1] * U })
    page.Face(value.OldValue, title(), K.value[2])
    place(value.OldValue, nil, nil, "LEFT", r, "LEFT", K.words * U, -K.value[1] * U)
    page.Face(value.NewValue, title(), K.value[3])
    place(value.NewValue, nil, nil, "LEFT", value.OldValue, "RIGHT", (K.arrow.gap + K.arrow.room) * U, 0)
    page.Face(object, strong(), K.name[2], "LEFT")
    page.Points(object, { "LEFT", r, "LEFT", K.words * U, 0 }, { "RIGHT", r, "RIGHT", -K.right * U, 0 })
end

-- The arrows from the old number to the new, each of two leaning strokes that meet in its tip.
local function paintArrows(r, o)
    local A, px = AT.card.arrow, Geometry.Px(r, 1)
    local k = U / px
    local w, tip, half = A.wide * k, A.tip * k, A.high / 2 * k
    for i = 1, ARROWS do
        local x = (i - 1) * A.apart * k
        Render.Quad(o.arrows[2 * i - 1], o.at, { { x, 0 }, { x + tip, half }, { x + w, 0 }, { x + w + tip, half } }, px)
        Render.Quad(o.arrows[2 * i], o.at, { { x + tip, half }, { x, 2 * half }, { x + w + tip, half }, { x + w, 2 * half } }, px)
    end
    for _, t in ipairs(o.arrows) do Render.Paint(t, Style.GOOD, 1) end
end

-- Card r with the game's picture of what it is. One with a model of its own has that on the plate.
local function paintCard(r, o)
    local v, portrait, px, value = ns.Windows.Values(), r.PortraitFrame.Portrait, Geometry.Px(r, 1), r.ValueIncreaseReward
    local side, atlas = AT.card.icon[2] * U / px, portrait:GetAtlas()
    o.Paint()
    if not atlas then Render.SetIcon(o.icon, portrait:GetTexture()) end
    Render.LeanIcon(o.cell, o.icon, side, side, side * 0.2, 5)
    if atlas then Game.Crop(o.icon, atlas, { left = 0.08, right = 0.92, top = 0.08, bottom = 0.92 }) end
    o.icon:SetShown(not r.PortraitFrame.ModelScene:IsShown())
    page.Letters(value.ValueName, v.controlText.color)
    page.Letters(value.OldValue, Style.TRACKER.quiet)
    page.Letters(value.NewValue, Style.GOOD)
    page.Letters(r.ObjectReward.ObjectName, v.controlText.color)
    if value:IsShown() then paintArrows(r, o) end
end

-- The cards in rows, two wide, or three where a level gives more than four things.
local function cards()
    if not (Level.on and ns.Windows.Values()) then return end
    local p, A, list = level(), AT.cards, {}
    for _, pool in ipairs({ p.rewardPoolLarge, p.rewardPoolSmall }) do for r in pool:EnumerateActive() do list[r.layoutIndex] = r end end
    local across = #list > 4 and 3 or 2
    local rows = math.max(1, math.ceil(#list / across))
    local wide, high = (A.wide - (across - 1) * A.across) / across, math.min(A.most, (A.high - (rows - 1) * A.down) / rows)
    for i, r in ipairs(list) do
        local o = made[r] or makeCard(r)
        if not o.on then
            local w, h = r:GetSize()
            undo[#undo + 1] = function() r:SetSize(w, h) end
            dressCard(r, o)
        end
        hang(r, dashboard(), A.x + (i - 1) % across * (wide + A.across), A.y + math.floor((i - 1) / across) * (high + A.down), wide, high)
        paintCard(r, o)
    end
end

-- == The page ==

local function makePane(p)
    pane = CreateFrame("Frame", nil, p)
    pane:SetAllPoints(p)
    pane:SetFrameLevel(p:GetFrameLevel())
    for i, key in ipairs({ "picture", "dark", "cut", "top", "foot", "rule" }) do pane[key] = Render.Solid(pane, "BACKGROUND", i - 9) end
    for _, key in ipairs({ "dark", "cut" }) do Render.Unsnapped(pane[key]) end
    pane.star = Game.Star(pane, AT.star)
    for _, key in ipairs({ "word", "favor", "count", "head", "follow" }) do pane[key] = Render.Text(pane) end
    pane.tag = Game.Tag(pane, pane.word, AT.tag[3], 1)
    pane.bar = Render.Bar(pane)
    pane.bar.back:SetAlpha(0)
end

local function layPane(f)
    local B, H, wide = AT.banner, AT.head, Housing.AT.wide - 10
    hang(pane.picture, f, 5, B.y, wide, B.high)
    hang(pane.top, f, 5, B.y - B.line, wide, B.line)
    hang(pane.foot, f, 5, B.y + B.high, wide, B.line)
    hang(pane.rule, f, H.x, H.y + H.rule[1], H.wide, H.rule[2])
    pane.star.Place(f)
    for key, a in pairs({ favor = { "LEFT", AT.favor }, count = { "RIGHT", AT.count }, head = { "LEFT", { H.x, H.y, H.size } } }) do
        pane[key]:ClearAllPoints()
        pane[key]:SetPoint(a[1], f, "TOPLEFT", a[2][1] * U, -a[2][2] * U)
        Render.Face(pane[key], title(), a[2][3] * U)
    end
    pane.tag.box:ClearAllPoints()
    pane.tag.box:SetPoint("TOPLEFT", f, "TOPLEFT", AT.tag[1] * U, -AT.tag[2] * U)
    hang(pane.bar, f, AT.bar[1], AT.bar[2], AT.bar[3], AT.bar[4])
    pane:Show()
    undo[#undo + 1] = function() pane:Hide() end
    page.Bar(pane.bar)
    pane.tag.Dress(page)
end

-- The way home, or back out of it, which waits while the game holds it back.
local function home()
    if not Level.on then return end
    local b = level().TeleportToHouseButton
    local o = Housing.Of(b)
    o.waits = not b.houseInfo or b.Cooldown:IsShown()
    o.Say(b.teleportToPlot and "Teleport home" or rawget(_G, "HOUSING_DASHBOARD_RETURN") or "Go back", AT.home[5])
    o.paint(nil, Passage.Lit(o))
end

local function paintBanner(p)
    local B, px = AT.banner, Geometry.Px(pane, 1)
    local k = U / px
    local top, foot, high, half = (B.top - 5) * k, (B.foot - 5) * k, B.high * k, B.cut * k / 2
    Game.Crop(pane.picture, p.Background:GetAtlas(), B.crop)
    Render.Paint(pane.picture, C.white, 1)
    Render.Quad(pane.dark, pane.picture, { { 0, 0 }, { 0, high }, { top, 0 }, { foot, high } }, px)
    Render.Paint(pane.dark, ns.Windows.Values().search.color, B.alpha)
    Render.SoftQuad(pane.cut, pane.picture, (Housing.AT.wide - 10) * k, high, { { top - half, 0 }, { top + half, 0 }, { foot + half, high }, { foot - half, high } }, px)
    for _, key in ipairs({ "cut", "top", "foot", "rule" }) do Render.Paint(pane[key], C.ink, 1) end
end

-- The house's own numbers, which come a moment after its name.
local function paintFavor(p, v)
    local have, favor, need = p.actualLevel, p.houseFavor, p.houseFavorNeeded
    local full = have and have >= p.maxLevel - 1
    pane.star.Say(have)
    pane.word:SetText("House level")
    pane.word:SetShown(have ~= nil)
    pane.tag.Paint(C.paper)
    pane.count:SetText(have and BreakUpLargeNumbers(favor) .. (full and "" or " / " .. BreakUpLargeNumbers(need)) or "")
    pane.bar:SetValue(full and 1 or have and need > 0 and math.min(favor / need, 1) or 0)
    page.PaintBar(pane.bar, v)
    if not (have and p.TrackFrame:GetElements()) then return end

    -- The line to the next level fills from this one's favor to the next one's.

    local from = C_Housing.GetHouseLevelFavorForLevel(have)
    steps.Paint(p.TrackFrame, have, not full and need > from and math.max(0, math.min((favor - from) / (need - from), 1)) or 0, p.maxLevel)
    pane.head:SetText(p.displayLevel == p.maxLevel and ("After level %d"):format(p.maxLevel - 1) or ("At level %d"):format(p.displayLevel or have + 1))
    cards()
end

function Level.paint()
    local v = ns.Windows.Values()
    if not (Level.on and v) then return end
    local p = level()
    paintBanner(p)
    pane.favor:SetText("House favor")
    for _, fs in ipairs({ pane.favor, pane.head }) do page.Letters(fs, soft()) end
    for _, fs in ipairs({ p.OwnerText, pane.count }) do page.Letters(fs, v.controlText.color) end
    for _, fs in ipairs({ p.AddressText, p.TrackFrame.ReminderText }) do page.Letters(fs, C.gold) end
    pane.follow:SetText(p.WatchFavorButton.Label:GetText())
    for _, fs in ipairs({ pane.follow, p.RewardsFrame.ComingSoonText }) do page.Letters(fs, Style.TRACKER.quiet) end
    home()
    paintFavor(p, v)
end

local function hooks(p)
    followed = true
    for _, key in ipairs({ "OnHouseSelected", "SelectHouseLevel", "OnTrackUpdate" }) do hooksecurefunc(p, key, Level.paint) end
    hooksecurefunc(p.TrackFrame, "SetSelection", steps.Seat)
    hooksecurefunc(p.RewardsFrame, "Layout", cards)
    hooksecurefunc(p.TeleportToHouseButton, "UpdateState", home)
    p.TeleportToHouseButton.Cooldown:HookScript("OnCooldownDone", home)
end

local PIECES = { "Background", "OwnerText", "AddressText", "TeleportToHouseButton", "CurrentLevelFrame", "TrackFrame", "WatchFavorButton", "RewardsFrame", "rewardPoolLarge",
    "rewardPoolSmall", "maxLevel" }

function Level.whole(f)
    local p = f.HouseInfoContent.ContentFrame.HouseUpgradeFrame
    for _, key in ipairs(PIECES) do if not (p and p[key]) then return false end end
    return steps.Whole(p.TrackFrame) and p.TrackFrame.ReminderText and p.WatchFavorButton.Label and p.TeleportToHouseButton.Cooldown and p.RewardsFrame.ComingSoonText and true or false
end

local function words(f, p)
    local N, A, L, H = AT.name, AT.address, AT.trackWord, AT.head
    page.Face(p.OwnerText, title(), N[3], "LEFT")
    place(p.OwnerText, N[4], 40, "LEFT", f, "TOPLEFT", N[1] * U, -N[2] * U)
    page.Face(p.AddressText, body(), A[3], "LEFT")
    place(p.AddressText, A[4], 22, "LEFT", f, "TOPLEFT", A[1] * U, -A[2] * U)
    page.Fade(p.WatchFavorButton.Label)                 -- Daylight UI gives a check's words its own font
    pane.follow:ClearAllPoints()
    pane.follow:SetPoint("LEFT", f, "TOPLEFT", L[1] * U, -L[2] * U)
    Render.Face(pane.follow, body(), L[3] * U)
    page.Face(p.TrackFrame.ReminderText, title(), 17)
    place(p.TrackFrame.ReminderText, nil, nil, "RIGHT", f, "TOPLEFT", (H.x + H.wide) * U, -H.y * U)
    page.Face(p.RewardsFrame.ComingSoonText, title(), 22)
    place(p.RewardsFrame.ComingSoonText, nil, nil, "CENTER", f, "TOPLEFT", Housing.AT.wide / 2 * U, -(AT.cards.y + AT.cards.high / 2) * U)
end

-- The game's row moves to its picked level again, by its size now.
local function again(p)
    if p.TrackFrame.selectedIndex then p:SelectLevel(p.displayLevel, true, true) end
end

function Level.dress(f)
    local p = f.HouseInfoContent.ContentFrame.HouseUpgradeFrame
    local track, star, T, S = p.TrackFrame, p.CurrentLevelFrame, AT.track, AT.star
    undo[#undo + 1] = function()
        again(p)
        p.RewardsFrame:MarkDirty()
    end
    if not pane then makePane(p) end
    page.Clear(p)
    page.Blank(p.Divider)
    page.Clear(track)
    layPane(f)
    words(f, p)

    -- What the game's own star says under the pointer stays.

    for _, r in ipairs({ star.HouseBarFrame, star.HouseLevelText }) do page.Fade(r) end
    page.Put(f, star, { S[1] - S[3] / 2, S[2] - S[3] / 2, S[3], S[3] })

    page.Fade(p.TeleportToHouseButton.Cooldown)
    Housing.Gold(p.TeleportToHouseButton, AT.home)
    place(p.WatchFavorButton, T[3], T[3], "LEFT", f, "TOPLEFT", T[1] * U, -T[2] * U)
    steps.Lay(f, track)
    if not followed then hooks(p) end
    again(p)
end
