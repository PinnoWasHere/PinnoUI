-- The Pet Journal page of retail's collections window (WindowCollections.lua) as Study 078 draws it.
--
-- - Left pane: the Mounts page's list (WindowJournals.lua). A pet's name and the rim of its icon are in its quality's color, with its level
--   on a tag. The pet that is out has a line in the class color round its icon.
-- - Right: the picked pet's card, and under it a card for each pet of the battle team. A card has the pet's icon and name on a strip, its
--   level on a gold tag and its abilities as leaning icons. One the pet is too low for is dim under its level. A pet under the highest level
--   has its experience along the card's foot.
-- - Foot: Random favorite pet, Heal pets, Find battle and Summon. Beside the window's title: how many you have.
--
-- The game keeps every word, number, icon and click. The drawing has no 3D pets and no family icons.

local _, ns = ...
local Collections = ns.WindowCollections
if not Collections then return end

local Style, Render, Passage, Media = ns.Style, ns.Render, ns.Passage, ns.Media
local Game, page, Journals, C = ns.GamePage, Collections.page, Collections.Journals, Style.COMIC
local U, hang, undo, place = Game.U, Game.Hang, page.undo, page.Place

-- In reference px (Study 078). x, wide: the cards. picked, team: a card's place from the window's top, its height, its icon, the size of its
-- name, and its abilities' place, size and step. words: where a card's words start. head: its strip. rule: every line's height. names, stats,
-- source: a line's middle from the card's top. heads: a heading's middle and its line. level: a tag's room past the icon, how far it stands
-- over the icon's foot, and its text's size. columns: where each of the picked pet's numbers starts. line: the line round an ability.
local AT = { x = 378, wide = 514, head = 36, rule = 3, name = 92, words = 104, pad = 16,
    picked = { y = 111, high = 170, face = 74, size = 20, spells = { 109, 75, 52, 62 }, source = 57, stats = 149, columns = { 16, 136, 242, 346 } },
    team = { y = 343, step = 132, high = 112, face = 70, size = 19, spells = { 333, 47, 48, 56 }, bar = { 104, 53, 214, 18 }, stats = 93, speed = 204 },
    face = { inset = 10, white = 2, ink = 5, picture = 7 }, level = { 8, 18, 17 }, heads = { { 81, 94 }, { 313, 326 } }, xp = 4,
    row = { words = 84, level = { 70, 36, 14 } }, line = 5,
    foot = { random = { 20, 190, 32 }, heal = { 226, 120, 32 }, battle = { 298, 124 }, summon = { 158, 130 } } }

local LOCKED = 0.4                                  -- an ability's opacity while the pet's level is too low for it

local made = {}                                     -- PinnoUI's pieces, by the frame they are on

local Pets = {}
Collections.Add("PetJournal", Pets)

-- PinnoUI's pieces on region r. Read only.
function Pets.Of(r) return made[r] end
Collections.Pets = Pets

local function title() return Media.FontFile(Style.TYPE.title.font) end
local function body() return Media.WindowFile("body") end
local function quality(petID) return Style.QUALITY[math.max(1, (select(5, C_PetJournal.GetPetStats(petID)) or 1) - 1)] end

-- == A level's tag ==

local tags = {}                                     -- a tag, by the frame the game's number is on

-- The tag behind the game's number fs on frame host, its right end x and its top y from region at's top left.
local function makeTag(host, fs, at, x, y, size)
    local o = { cell = Render.Cell(host, "OVERLAY", -3), fs = fs, size = size }
    o.cell.box:SetPoint("TOPRIGHT", at, "TOPLEFT", x * U, -y * U)
    tags[fs:GetParent()] = o
    return o
end

local function dressTag(o)
    page.Face(o.fs, title(), o.size)
    place(o.fs, nil, nil, "CENTER", o.cell.box, "CENTER", 0, 0)
    undo[#undo + 1] = function() Render.CellAway(o.cell) end
end

local function paintTag(o, color)
    if not o.fs:IsShown() then return Render.CellAway(o.cell) end
    local px = ns.Geometry.Px(o.cell.host, 1)
    local w, h = o.fs:GetUnboundedStringWidth() + 1.15 * o.size * U, 1.5 * o.size * U
    o.cell.box:SetSize(w, h)
    Render.CellPaint(o.cell, w / px, h / px, h / px * C.button.lean, "plate", { color = color, alpha = 1 }, { color = C.ink, alpha = 1, size = C.button.line })
    o.letters = Style.Letters(color)
    Render.TextColor(o.fs, o.letters, 1)
end

-- The Skins make dark letters light again, with a shadow.
ns.Daylight.Controls.GameInk(function(f)
    local o = tags[f]
    if not (Pets.on and o and o.letters) then return end
    o.fs:SetShadowOffset(0, 0)
    Render.TextColor(o.fs, o.letters, 1)
end)

-- == The list ==

local function petRow(b)
    if not (Pets.on and b.speciesID) then return end
    local d, L = b.dragButton, AT.row.level
    Journals.Dress(b, { b.background, b.selectedTexture, b:GetHighlightTexture(), b.iconBorder, b.petTypeIcon, b.newGlow, b.subName }, AT.row.words)
    local o = made[b]
    if not o then
        o = { tag = makeTag(d, d.level, b, L[1], L[2], L[3]) }
        made[b] = o
    end
    if not o.on then
        o.on = true
        dressTag(o.tag)
        page.Face(b.new, title(), 15)
        place(b.isDead, Journals.AT.row.picture, Journals.AT.row.picture, "CENTER", b.icon, "CENTER", 0, 0)
        undo[#undo + 1] = function() o.on = false end
    end
    local v = ns.Windows.Values()
    if not v then return end
    b.name:SetHeight(0)
    local ink = b.owned and b.petID and b.iconBorder:IsShown() and quality(b.petID) or nil
    Journals.Row(b, b.owned == true, ink, b.subName:IsShown() and b.subName:GetText() or nil, b.selected == true, b.petID or b.speciesID, ink)
    Render.Paint(Journals.Of(b).well, d.ActiveTexture:IsShown() and v.tab.color or C.ink, 1)
    paintTag(o.tag, C.white)
    Render.TextColor(b.new, C.gold, 1)
end

-- == An ability ==

local function paintAbility(b)
    local o, v = made[b], ns.Windows.Values()
    if not (Pets.on and v) then return end
    local px, locked = ns.Geometry.Px(b, 1), b.LevelRequirement:IsShown()
    local side = b:GetWidth() / px
    local share = b.GetChecked and b:GetChecked() and 1 or Passage.Lit(o)
    Render.LeanIcon(o.cell, b.icon, side, side, side * 0.2, AT.line * U / px, Style.Toward(locked and C.ink or C.white, v.tab.color, share))
    b.icon:SetAlpha(locked and LOCKED or 1)
    Render.TextColor(b.LevelRequirement, C.white, 1)
end

-- Ability button b with its pictures gone but the icon's. size: in reference px, nil: the game's.
local function dressAbility(b, size, ...)
    local o = made[b]
    if not o then
        o = { cell = Render.Cell(b, "BACKGROUND", -3) }
        o.cell.box:SetAllPoints(b)
        made[b] = o
        for name, is in pairs({ OnEnter = true, OnLeave = false }) do
            b:HookScript(name, function() if Pets.on then Passage.Light(o, is, function() paintAbility(b) end) end end)
        end
    end
    if size then place(b, size, size, ...) end
    page.Clear(b, { [b.icon] = true })
    for _, key in ipairs({ "GetHighlightTexture", "GetPushedTexture", "GetCheckedTexture" }) do      -- the game sets their opacity again
        if b[key] then page.Blank(b[key](b)) end
    end
    local icon = b.icon
    place(icon, nil, nil, "CENTER", b, "CENTER", 0, 0)
    undo[#undo + 1] = function()
        Render.LeanIconAway(o.cell, icon)
        icon:SetAlpha(1)
        Passage.Forget(o)
    end
    page.Face(b.LevelRequirement, title(), 20)
end

-- == A card ==

-- The card on frame host with the pet's face on frame on, M its measures (AT.picked, AT.team). icon, name, sub, level: the game's.
local function dressCard(host, on, M, icon, name, sub, level)
    local F, W, R = AT.face, AT.wide, AT.rule
    local o = made[host]
    if not o then
        o = { icon = icon, name = name, sub = sub, card = {}, face = {} }
        for i, key in ipairs({ "edge", "fill", "head", "line" }) do o.card[key] = Render.Solid(host, "BACKGROUND", i - 1) end
        for i, key in ipairs({ "white", "well", "rim" }) do o.face[key] = Render.Solid(on, "BACKGROUND", i + 4) end
        hang(o.card.edge, host, -R, -R, W + 2 * R, M.high + 2 * R)
        hang(o.card.fill, host, 0, 0, W, M.high)
        hang(o.card.head, host, 0, 0, W, AT.head)
        hang(o.card.line, host, 0, AT.head, W, R)
        for key, by in pairs({ white = 0, well = F.white, rim = F.ink }) do
            hang(o.face[key], host, F.inset + by, F.inset + by, M.face - 2 * by, M.face - 2 * by)
        end
        o.tag = makeTag(on, level, host, F.inset + M.face + AT.level[1], F.inset + M.face - AT.level[2], AT.level[3])
        made[host] = o
    end
    for _, t in pairs(o.card) do t:Show() end
    undo[#undo + 1] = function()
        for _, set in ipairs({ o.card, o.face }) do for _, t in pairs(set) do t:Hide() end end
    end
    local picture = M.face - 2 * F.picture
    place(icon, picture, picture, "TOPLEFT", host, "TOPLEFT", (F.inset + F.picture) * U, -(F.inset + F.picture) * U)
    local crop = { icon:GetTexCoord() }
    icon:SetTexCoord(unpack(Render.ICON_CROP))
    undo[#undo + 1] = function() icon:SetTexCoord(unpack(crop)) end
    page.Face(name, title(), M.size, "LEFT")
    place(name, nil, nil, "LEFT", host, "TOPLEFT", AT.name * U, -AT.head / 2 * U)
    name:SetWidth(0)
    page.Face(sub, body(), 16, "LEFT")
    place(sub, nil, nil, "LEFT", name, "RIGHT", 10 * U, 0)
    dressTag(o.tag)
    return o
end

-- q: the pet's quality color, or nil. headed: whether it has its strip.
local function paintCard(o, v, q, headed)
    Render.Paint(o.card.edge, C.ink, 1)
    Render.Paint(o.card.fill, v.strip.color, 1)
    Render.Paint(o.card.head, v.stripHead.color, headed and 1 or 0)
    Render.Paint(o.card.line, C.ink, headed and 1 or 0)
    Render.Paint(o.face.white, C.white, 1)
    Render.Paint(o.face.well, C.ink, 1)
    Render.Paint(o.face.rim, q or C.ink, 1)
    for _, t in pairs(o.face) do t:SetShown(o.icon:IsShown()) end
    o.name:SetHeight(0)
    Render.TextColor(o.name, q or v.controlText.color, 1)
    Render.TextColor(o.sub, Style.TRACKER.quiet, 1)
    paintTag(o.tag, C.gold)
end

-- Experience bar b along the foot of the card on frame host. Its numbers are in its tooltip too.
local function dressExperience(b, host, M)
    page.Clear(b, { [b:GetStatusBarTexture()] = true })
    place(b, AT.wide, AT.xp, "BOTTOMLEFT", host, "TOPLEFT", 0, -M.high * U)
    page.Bar(b)
    page.Fade(b.rankText)
end

-- A model of the game's, unseen, and nothing to click.
local function noModel(scene)
    page.Fade(scene)
    for _, r in ipairs({ scene, scene.cardButton }) do
        r:EnableMouse(false)
        undo[#undo + 1] = function() r:EnableMouse(true) end
    end
end

-- Quiet words of PinnoUI's own on frame host.
local function word(host, key)
    local o = made[host] or {}
    made[host] = o
    o[key] = o[key] or Render.Text(host)
    Render.Face(o[key], body(), 16 * U)
    o[key]:Show()
    undo[#undo + 1] = function() o[key]:Hide() end
    return o[key]
end

-- == The picked pet ==

local STATS = { { "HealthFrame", "health", "PET_BATTLE_STAT_HEALTH" }, { "PowerFrame", "power", "PET_BATTLE_STAT_POWER" },
    { "SpeedFrame", "speed", "PET_BATTLE_STAT_SPEED" }, { "QualityFrame", "quality", "PET_BATTLE_STAT_QUALITY" } }

local function dressPicked(f, c)
    local M, p = AT.picked, c.PetInfo
    place(c, AT.wide, M.high, "TOPLEFT", f, "TOPLEFT", AT.x * U, -M.y * U)
    page.Clear(c)
    place(p, AT.wide - 110, M.spells[2] - 2, "TOPLEFT", c, "TOPLEFT", 0, 0)
    page.Clear(p, { [p.icon] = true, [p.isDead] = true })
    local o = dressCard(c, p, M, p.icon, p.name, p.subName, p.level)
    place(p.isDead, M.face, M.face, "CENTER", p.icon, "CENTER", 0, 0)
    page.Face(p.new, title(), 15)
    o.source = word(p, "source")
    o.source:SetPoint("LEFT", c, "TOPLEFT", AT.words * U, -M.source * U)
    o.source:SetWidth((AT.wide - AT.words - AT.pad) * U)
    o.source:SetJustifyH("LEFT")
    o.source:SetWordWrap(false)
    noModel(c.modelScene)

    place(c.TypeInfo, 100, AT.head, "TOPRIGHT", c, "TOPRIGHT", 0, 0)
    page.Fade(c.TypeInfo.typeIcon)
    page.Face(c.TypeInfo.type, body(), 16, "RIGHT")
    place(c.TypeInfo.type, nil, nil, "RIGHT", c.TypeInfo, "RIGHT", -AT.pad * U, 0)
    page.Face(c.CannotBattleText, body(), 16, "LEFT")
    place(c.CannotBattleText, nil, nil, "LEFT", c, "TOPLEFT", AT.words * U, -(M.spells[2] + M.spells[3] / 2) * U)

    for i, s in ipairs(STATS) do
        local r = c[s[1]]
        place(r, (M.columns[i + 1] or AT.wide) - M.columns[i] - 4, 24, "LEFT", c, "TOPLEFT", M.columns[i] * U, -M.stats * U)
        page.Clear(r)
        local label = word(r, "label")
        label:SetText(rawget(_G, s[3]) or "")
        label:SetPoint("LEFT", r, "LEFT", 0, 0)
        page.Face(r[s[2]], Media.WindowFile("strong"), 16, "LEFT")
        place(r[s[2]], nil, nil, "LEFT", label, "RIGHT", 10 * U, 0)
    end
    page.Fade(c.HealthFrame.healthBar)
    for i = 1, 6 do
        dressAbility(c["spell" .. i], M.spells[3], "TOPLEFT", c, "TOPLEFT", (M.spells[1] + (i - 1) * M.spells[4]) * U, -M.spells[2] * U)
    end
    dressExperience(c.xpBar, c, M)
end

-- Where a pet comes from, on one line in one color.
local function source(s)
    return (Journals.Plain(s or ""):gsub("|n", "\n"):gsub("%s*\n%s*", ", "):gsub("^[,%s]+", ""):gsub("[,%s]+$", ""))
end

local function paintPicked()
    local v = ns.Windows.Values()
    if not (Pets.on and v) then return end
    local c = PetJournalPetCard
    local o, q = made[c], c.petID and quality(c.petID) or nil
    paintCard(o, v, q, true)
    o.source:SetText(source(c.speciesID and c.PetInfo.sourceText))
    Render.TextColor(o.source, Style.TRACKER.quiet, 1)
    Render.TextColor(c.PetInfo.new, C.gold, 1)
    Render.TextColor(c.TypeInfo.type, Style.TRACKER.quiet, 1)
    Render.TextColor(c.CannotBattleText, Style.TRACKER.quiet, 1)
    for _, s in ipairs(STATS) do
        Render.TextColor(made[c[s[1]]].label, Style.TRACKER.quiet, 1)
        Render.TextColor(c[s[1]][s[2]], s[2] == "quality" and q or v.controlText.color, 1)
    end
    for i = 1, 6 do paintAbility(c["spell" .. i]) end
    page.PaintBar(c.xpBar, v)
end

-- == The team ==

local function dressPlate(f, p, i)
    local M, h = AT.team, p.healthFrame
    place(p, AT.wide, M.high, "TOPLEFT", f, "TOPLEFT", AT.x * U, -(M.y + (i - 1) * M.step) * U)
    page.Clear(p, { [p.icon] = true, [p.isDead] = true })
    dressCard(p, p, M, p.icon, p.name, p.subName, p.level)
    place(p.isDead, M.face, M.face, "CENTER", p.icon, "CENTER", 0, 0)
    place(p.dragButton, M.face, M.face, "CENTER", p.icon, "CENTER", 0, 0)
    page.Clear(p.dragButton)
    page.Points(p.MenuRegion, { "TOPLEFT", p, "TOPLEFT", AT.name * U, 0 }, { "BOTTOMRIGHT", p, "TOPRIGHT", 0, -AT.head * U })
    local glow = p.setButton:GetRegions()
    place(glow, M.face + 16, M.face + 16, "CENTER", p.icon, "CENTER", 0, 0)
    noModel(p.modelScene)

    local B = M.bar
    place(h, B[3], B[4] + 8, "TOPLEFT", p, "TOPLEFT", B[1] * U, -(B[2] - 4) * U)
    for _, r in ipairs({ h:GetChildren() }) do if r ~= h.healthBar then page.Fade(r) end end
    page.Clear(h.healthBar, { [h.healthBar:GetStatusBarTexture()] = true })
    place(h.healthBar, B[3], B[4], "LEFT", h, "LEFT", 0, 0)
    page.Bar(h.healthBar, h.healthValue, 15, 10)
    for key, x in pairs({ power = AT.words, speed = M.speed }) do
        word(h, key):SetPoint("LEFT", p, "TOPLEFT", x * U, -M.stats * U)
    end
    for n = 1, 3 do
        dressAbility(p["spell" .. n], M.spells[3], "TOPLEFT", p, "TOPLEFT", (M.spells[1] + (n - 1) * M.spells[4]) * U, -M.spells[2] * U)
    end
    dressExperience(p.xpBar, p, M)

    -- A slot with no pet, or one you have not earned yet.

    page.Clear(p.helpFrame)
    place(p.helpFrame, AT.wide, M.high, "TOPLEFT", p, "TOPLEFT", 0, 0)
    for _, at in ipairs({ { p.helpFrame.text, 60, body(), 16 }, { p.emptyslot.slot, AT.head / 2, title(), M.size }, { p.emptyslot.draghere, 74, body(), 16 } }) do
        page.Face(at[1], at[3], at[4], "LEFT")
        place(at[1], nil, nil, "LEFT", p, "TOPLEFT", AT.pad * U, -at[2] * U)
        at[1]:SetWidth((AT.wide - 2 * AT.pad) * U)
    end
    place(p.requirement, AT.wide - 2 * AT.pad, 24, "LEFT", p, "TOPLEFT", AT.pad * U, -M.stats * U)
    page.Face(p.requirement.str, Media.WindowFile("strong"), 16, "LEFT")
end

local function paintTeam()
    local v = ns.Windows.Values()
    if not (Pets.on and v) then return end
    for i = 1, 3 do
        local p = PetJournal.Loadout["Pet" .. i]
        local own = made[p.healthFrame]
        paintCard(made[p], v, p.petID and quality(p.petID) or nil, p.petID ~= nil or p.emptyslot:IsShown())
        if p.petID then
            local _, _, power, speed = C_PetJournal.GetPetStats(p.petID)
            own.power:SetText((rawget(_G, "PET_BATTLE_STAT_POWER") or "") .. " " .. power)
            own.speed:SetText((rawget(_G, "PET_BATTLE_STAT_SPEED") or "") .. " " .. speed)
        end
        for _, fs in ipairs({ own.power, own.speed, p.helpFrame.text, p.emptyslot.draghere }) do Render.TextColor(fs, Style.TRACKER.quiet, 1) end
        Render.TextColor(p.emptyslot.slot, v.quietText.color, 1)
        page.PaintBar(p.healthFrame.healthBar, v, Style.PET_HEALTH)
        page.PaintBar(p.xpBar, v)
        for n = 1, 3 do paintAbility(p["spell" .. n]) end
    end
end

-- The two abilities to pick from, under the one you clicked. The game sets their place.
local function dressChoice(s)
    local o = made[s]
    if not o then
        o = { edge = Render.Solid(s, "BACKGROUND", -6), fill = Render.Solid(s, "BACKGROUND", -5) }
        for key, out in pairs({ edge = 7, fill = 4 }) do
            o[key]:SetPoint("TOPLEFT", s, "TOPLEFT", -out * U, 0)
            o[key]:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", out * U, (4 - out) * U)
        end
        made[s] = o
    end
    page.Clear(s, { [o.edge] = true, [o.fill] = true })
    o.edge:Show()
    o.fill:Show()
    undo[#undo + 1] = function()
        o.edge:Hide()
        o.fill:Hide()
    end
    for i = 1, 2 do dressAbility(s["Spell" .. i]) end
end

local function paintChoice()
    local v = ns.Windows.Values()
    if not (Pets.on and v) then return end
    local s = PetJournal.SpellSelect
    Render.Paint(made[s].edge, C.ink, 1)
    Render.Paint(made[s].fill, v.stripHead.color, 1)
    for i = 1, 2 do paintAbility(s["Spell" .. i]) end
end

-- == On and off ==

-- A heading over an ink line on frame host.
local function heading(f, host, s, at)
    local o = made[host] or {}
    made[host] = o
    if not o.heading then
        o.heading, o.line = Render.Text(host), Render.Solid(host, "BACKGROUND", 1)
        o.heading:SetPoint("LEFT", f, "TOPLEFT", AT.x * U, -at[1] * U)
        hang(o.line, f, AT.x, at[2], AT.wide, AT.rule)
    end
    Render.Face(o.heading, title(), 18 * U)
    o.heading:SetText(s)
    o.heading:Show()
    o.line:Show()
    undo[#undo + 1] = function()
        o.heading:Hide()
        o.line:Hide()
    end
end

local function achievements(f, b)
    local mid = AT.heads[2][1]
    page.Clear(b)
    place(b, 210, 24, "RIGHT", f, "TOPLEFT", (AT.x + AT.wide) * U, -mid * U)
    page.Face(b.SumText, body(), 16, "RIGHT")
    place(b.SumText, nil, nil, "RIGHT", b, "RIGHT", 0, 0)
    local label = word(b, "label")
    label:SetText("Pet achievements")
    label:SetPoint("RIGHT", b.SumText, "LEFT", -6 * U, 0)
end

function Pets.whole(r)
    local c, team, s = r.PetCard, r.Loadout, r.SpellSelect
    if not (r.ScrollBox and r.ScrollBox:GetView() and r.ScrollBar and r.searchBox and r.FilterDropdown and r.PetCount and r.PetCount.Count and r.LeftInset and r.RightInset
        and r.PetCardInset and r.loadoutBorder and r.MainHelpButton and r.HealPetSpellFrame and r.SummonRandomPetSpellFrame and r.FindBattleButton
        and r.SummonButton and r.AchievementStatus and r.AchievementStatus.SumText and c and c == PetJournalPetCard and c.PetInfo and c.TypeInfo and c.modelScene and c.xpBar
        and c.spell6 and c.QualityFrame and team and s and s.Spell1 and s.Spell2) then return false end
    for i = 1, 3 do
        local p = team["Pet" .. i]
        if not (p and p.healthFrame and p.healthFrame.healthBar and p.xpBar and p.spell3 and p.MenuRegion and p.emptyslot and p.requirement and p.helpFrame) then return false end
    end
    return true
end

local followed = false

function Pets.dress(f, r)
    Collections.Search(f, r.searchBox, Journals.AT.search)
    Collections.Dropdown(f, r.FilterDropdown, Journals.AT.filter)
    local relay = Journals.List(f, r, r.ScrollBox, r.ScrollBar, "CompanionListButtonTemplate", Collections.AT.head + Collections.AT.rule)
    for _, key in ipairs({ "LeftInset", "RightInset", "PetCardInset", "PetCount", "loadoutBorder" }) do page.Fade(r[key]) end
    r.MainHelpButton:Hide()                         -- Daylight UI hangs it over the title's tag
    undo[#undo + 1] = function() r.MainHelpButton:Show() end
    heading(f, r, "Picked pet", AT.heads[1])
    heading(f, r.Loadout, "Battle pet team", AT.heads[2])
    achievements(f, r.AchievementStatus)
    dressPicked(f, r.PetCard)
    for i = 1, 3 do dressPlate(f, r.Loadout["Pet" .. i], i) end
    dressChoice(r.SpellSelect)
    Journals.Spell(f, r.SummonRandomPetSpellFrame, AT.foot.random, "Random favorite pet")
    Journals.Spell(f, r.HealPetSpellFrame, AT.foot.heal, "Heal pets")
    Collections.Button(f, r.FindBattleButton, nil, AT.foot.battle[1], false, AT.foot.battle[2])
    Collections.Button(f, r.SummonButton, nil, AT.foot.summon[1], true, AT.foot.summon[2])
    if not followed then
        followed = true
        hooksecurefunc("PetJournal_InitPetButton", petRow)
        hooksecurefunc("PetJournal_UpdatePetCard", paintPicked)
        hooksecurefunc("PetJournal_UpdatePetLoadOut", paintTeam)
        hooksecurefunc("PetJournal_ShowPetSelect", paintChoice)
        hooksecurefunc(r.PetCount.Count, "SetText", Collections.Follow)
    end
    relay()
end

function Pets.paint(v)
    local r = PetJournal
    Journals.PaintList(r, v)
    for _, host in ipairs({ r, r.Loadout }) do
        Render.TextColor(made[host].heading, Style.Mix(v.tab.color, C.white, 0.35), 1)
        Render.Paint(made[host].line, C.ink, 1)
    end
    for _, fs in ipairs({ r.AchievementStatus.SumText, made[r.AchievementStatus].label }) do Render.TextColor(fs, Style.TRACKER.quiet, 1) end
    paintPicked()
    paintTeam()
    paintChoice()
    for _, b in ipairs({ r.SummonRandomPetSpellFrame, r.HealPetSpellFrame }) do Journals.PaintSpell(b) end
    for _, b in ipairs({ r.FindBattleButton, r.SummonButton }) do Collections.Of(b).paint() end
    r.ScrollBox:ForEachFrame(petRow)
end

function Pets.line()
    local n = PetJournal.PetCount.Count:GetText()
    return n and n .. " " .. (rawget(_G, "PETS") or "Pets"):lower() or nil
end
