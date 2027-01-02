-- The game's Professions overview (retail's ProfessionsBookFrame) in the look of Daylight UI's windows (Study 079). Shells.lua draws its box
-- and its title's tag and says when it stands in PenUltimate UI's look (Book.Stand).
--
-- - Header: a strip with a line under it.
-- - A main profession: a box with its name on the title strip, an Unlearn button at that strip's end, its icon, its skill bar and its spells in
--   one row. One not learned yet has its icon in gray and the game's words beside it.
-- - Cooking, Fishing and Archaeology: a heading over a rule, and the same row without a box.
-- - A spell: its icon in an ink edge, its name beside it, and a line in the class color round both under the pointer or while its window is open.
--
-- The game keeps every word, number, icon and click. Its spell buttons are secure, so nothing is placed in a fight. Its art goes and comes back
-- with the look.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Passage, Media = ns.Daylight, ns.Style, ns.Render, ns.Passage, ns.Media
local C = Style.COMIC

local Book = {}
ns.WindowProfessions = Book
ns.GamePage.Add("ProfessionsBookFrame", Book)

-- In reference px (Study 079). at: a main profession's top, and gap: from one to the next. title: its strip. name, bar, text: how far in they
-- stand. spells: the first one's place from the right, step: to the second. minor: the same of the three below.
local AT = { wide = 820, high = 690, head = 52, side = 20, dots = 132, rule = 3,
    main = { at = 70, gap = 158, high = 136, title = 32, pad = 14, icon = 78, iconTop = 46, name = 110, nameY = 65, barY = 88, barHigh = 20, spellY = 62 },
    minor = { at = 380, gap = 100, high = 92, headY = 14, ruleY = 30, pad = 4, nameY = 49, barY = 62, barHigh = 18, spellY = 38, textY = 42, text = 560 },
    bar = 210, spells = 446, step = 214, spell = 46, spellName = 12, spellWide = 146, unlearn = { 82, 24, 14 } }

local MAIN = { "PrimaryProfession1", "PrimaryProfession2" }
local MINOR = { "SecondaryProfession1", "SecondaryProfession2", "SecondaryProfession3" }

local Game = ns.GamePage
local page = Game.New()
local U, hang, undo = Game.U, Game.Hang, page.undo
local place, blank, face = page.Place, page.Blank, page.Face
local on, wanted = false, false
local hooked = false
local font                                          -- the windows' font it was dressed in
local made = {}                                     -- PenUltimate UI's pieces: { header, line and dots (GamePage.lua), [panel] = pieces }

-- == The game's own pieces, kept ==

-- The game's builds spell some of these two ways.
local function part(p, name) return p[name] or p[name:sub(1, 1):lower() .. name:sub(2)] end

local function panel(f, name)
    local at = f.ProfessionsContentFrame
    return type(at) == "table" and at[name] or rawget(_G, name)
end

-- == A spell ==

local function light(b, o, share)
    local v = ns.Windows.Values()
    if not v then return end
    Render.Paint(o.edge, C.ink, share)
    Render.Paint(o.ring, v.tab.color, share)
    Render.Paint(o.wash, v.fieldOver.color, share)
    for _, t in ipairs({ o.edge, o.ring, o.wash }) do t:SetShown(share > 0) end
end

local function lit(b, o)
    if not on then return end
    Passage.Light(o, o.hot or b:GetChecked() == true, function(_, share) light(b, o, share) end)
end

local function spell(b)
    local o, S = made[b], AT.spell
    if not o then
        o = {}
        for i, key in ipairs({ "edge", "ring", "wash", "icon" }) do o[key] = Render.Solid(b, "BACKGROUND", i) end
        hang(o.edge, b, -6, -6, AT.step - 4, S + 12)
        hang(o.ring, b, -4, -4, AT.step - 8, S + 8)
        hang(o.wash, b, -2, -2, AT.step - 12, S + 4)
        hang(o.icon, b, -2, -2, S + 4, S + 4)
        light(b, o, 0)
        made[b] = o
        b:HookScript("OnEnter", function() o.hot = true lit(b, o) end)
        b:HookScript("OnLeave", function() o.hot = false lit(b, o) end)
        b:HookScript("OnHide", function()
            o.hot = false
            Passage.Light(o, false, function(_, share) light(b, o, share) end, true)
        end)
        hooksecurefunc(b, "SetChecked", function() lit(b, o) end)
    end
    Render.Paint(o.icon, C.ink, 1)
    o.icon:Show()
    undo[#undo + 1] = function()
        o.icon:Hide()
        Passage.Light(o, false, function(_, share) light(b, o, share) end, true)
    end
    local icon = b.IconTexture
    icon:SetTexCoord(unpack(Render.ICON_CROP))
    undo[#undo + 1] = function() Render.WholeIcon(icon) end
    blank(b.NameFrame or rawget(_G, (b:GetName() or "") .. "NameFrame"))
    for _, name in ipairs({ "GetPushedTexture", "GetHighlightTexture", "GetCheckedTexture" }) do blank(b[name](b)) end
    face(b.spellString, Media.WindowFile("strong"), 16, "LEFT")
    place(b.spellString, nil, nil, "LEFT", b, "RIGHT", AT.spellName * U, 0)
    b.spellString:SetWidth(AT.spellWide * U)
    face(b.subSpellString, Media.WindowFile("body"), 14, "LEFT")
    lit(b, o)
end

-- == The skill bar ==

local PIECES = { "Left", "Right", "BGLeft", "BGRight", "BGMiddle" }
local KEYS = { "capLeft", "capRight", "BGLeft", "BGRight", "BGMiddle" }

local function bar(b)
    for i, key in ipairs(KEYS) do blank(b[key] or rawget(_G, (b:GetName() or "") .. PIECES[i])) end
    made[b] = page.Bar(b, b.rankText)
end

-- == Unlearn ==

-- The game's button takes its size from what is in it.
local function unlearn(b, at)
    local o, W, H = made[b], AT.unlearn[1], AT.unlearn[2]
    if not o then
        o = Game.Plate(b, W, H, Style.HARM)
        made[b] = o
    end
    o.Say(rawget(_G, "UNLEARN") or "Unlearn", AT.unlearn[3])
    local scale = b:GetScale()
    b:SetScale(1)
    b.Icon:Hide()
    o.f:Show()
    undo[#undo + 1] = function()
        b:SetScale(scale)
        b.Icon:Show()
        o.f:Hide()
    end
    local M = AT.main
    place(b, W, H, "RIGHT", at, "TOPRIGHT", -M.pad * U, -M.title / 2 * U)
end

-- == A profession ==

local function row(p, M, x)
    for i, key in ipairs({ "SpellButton1", "SpellButton2" }) do
        local b = p[key]
        place(b, AT.spell, AT.spell, "TOPLEFT", p, "TOPRIGHT", ((i - 1) * AT.step - AT.spells) * U, -M.spellY * U)
        spell(b)
    end
    local s = part(p, "StatusBar")
    place(s, AT.bar, M.barHigh, "TOPLEFT", p, "TOPLEFT", x * U, -M.barY * U)
    bar(s)
    local rank = part(p, "Rank")
    face(rank, Media.WindowFile("strong"), 17, "LEFT")
    place(rank, nil, nil, "LEFT", p, "TOPLEFT", x * U, -M.nameY * U)
end

local function heading(p, x, y)
    for _, fs in ipairs({ part(p, "ProfessionName"), p.missingHeader }) do
        face(fs, Media.FontFile(Style.TYPE.title.font), 20, "LEFT")
        place(fs, nil, nil, "LEFT", p, "TOPLEFT", x * U, -y * U)
    end
end

local function words(p, x, y, wide)
    face(p.missingText, Media.WindowFile("body"), 16, "LEFT")
    place(p.missingText, nil, nil, "TOPLEFT", p, "TOPLEFT", x * U, -y * U)
    p.missingText:SetWidth(wide * U)
end

local function pieces(p, list)
    local o = made[p]
    if not o then
        o = {}
        for i, key in ipairs(list) do o[key] = Render.Solid(p, "BACKGROUND", i - 8) end
        made[p] = o
    end
    for _, t in pairs(o) do t:Show() end
    undo[#undo + 1] = function() for _, t in pairs(o) do t:Hide() end end
    return o
end

local WIDE = AT.wide - 2 * AT.side

local function main(f, p, i)
    local M, R = AT.main, AT.rule
    place(p, WIDE, M.high, "TOPLEFT", f, "TOPLEFT", AT.side * U, -(M.at + (i - 1) * M.gap) * U)
    local o = pieces(p, { "edge", "fill", "title", "line", "ring", "well" })
    hang(o.edge, p, -R, -R, WIDE + 2 * R, M.high + 2 * R)
    hang(o.fill, p, 0, 0, WIDE, M.high)
    hang(o.title, p, 0, 0, WIDE, M.title)
    hang(o.line, p, 0, M.title, WIDE, R)
    hang(o.ring, p, M.pad, M.iconTop, M.icon, M.icon)
    hang(o.well, p, M.pad + 2, M.iconTop + 2, M.icon - 4, M.icon - 4)

    blank(p.IconBorder or rawget(_G, (p:GetName() or "") .. "IconBorder"))
    local icon = p.icon
    local alpha, mode = icon:GetAlpha(), icon:GetBlendMode()
    if p.CircleMask then
        icon:RemoveMaskTexture(p.CircleMask)
        undo[#undo + 1] = function() icon:AddMaskTexture(p.CircleMask) end
    end
    icon:SetBlendMode("BLEND")
    icon:SetTexCoord(unpack(Render.ICON_CROP))
    undo[#undo + 1] = function()
        icon:SetBlendMode(mode)
        Render.WholeIcon(icon)
        icon:SetDesaturated(true)
        icon:SetAlpha(alpha)
    end
    place(icon, M.icon - 10, M.icon - 10, "CENTER", o.ring, "CENTER", 0, 0)

    heading(p, M.pad, M.title / 2)
    words(p, M.name, M.nameY - 9, WIDE - M.name - M.pad)
    row(p, M, M.name)
    if p.UnlearnButton then unlearn(p.UnlearnButton, p) end
end

local function minor(f, p, i)
    local M = AT.minor
    place(p, WIDE, M.high, "TOPLEFT", f, "TOPLEFT", AT.side * U, -(M.at + (i - 1) * M.gap) * U)
    local o = pieces(p, { "line" })
    hang(o.line, p, 0, M.ruleY, WIDE, AT.rule)
    heading(p, 0, M.headY)
    words(p, M.pad, M.textY, M.text)
    row(p, M, M.pad)
end

-- == Colors ==

local function each(f, paint)
    for _, name in ipairs(MAIN) do paint(panel(f, name), true) end
    for _, name in ipairs(MINOR) do paint(panel(f, name), false) end
end

-- The colors, again after each of the game's own updates, which color some of these.
local function paint()
    local v, f = ns.Windows.Values(), rawget(_G, "ProfessionsBookFrame")
    if not (on and v) then return end
    local pale = Style.Mix(v.tab.color, C.white, 0.35)
    page.PaintGround(v)
    each(f, function(p, big)
        local o = made[p]
        Render.Paint(o.line, C.ink, 1)
        if big then
            Render.Paint(o.edge, C.ink, 1)
            Render.Paint(o.fill, v.strip.color, 1)
            Render.Paint(o.title, v.boxHead.color, 1)
            Render.Paint(o.well, C.ink, 1)
            local known = not p.missingHeader:IsShown()
            Render.Paint(o.ring, known and C.white or v.quietText.color, 1)
            p.icon:SetDesaturated(not known)
            p.icon:SetAlpha(known and 1 or 0.5)
            local b = made[p.UnlearnButton]
            if b then b.paint(nil, Passage.Lit(b)) end
        end
        Render.TextColor(part(p, "ProfessionName"), big and v.boxHead.text or pale, 1)
        Render.TextColor(p.missingHeader, pale, 1)
        Render.TextColor(p.missingText, Style.TRACKER.quiet, 1)
        Render.TextColor(part(p, "Rank"), v.controlText.color, 1)
        page.PaintBar(part(p, "StatusBar"), v)
        for _, key in ipairs({ "SpellButton1", "SpellButton2" }) do
            local b = p[key]
            b:GetHighlightTexture():SetTexture(Media.COMIC.clear)
            Render.TextColor(b.spellString, v.controlText.color, 1)
            Render.TextColor(b.subSpellString, Style.TRACKER.quiet, 1)
            light(b, made[b], Passage.Lit(made[b]))
        end
    end)
end

-- == On and off ==

local function away()
    if not on then return end
    on = false
    page.Back()
    local f = rawget(_G, "ProfessionsBookFrame")
    if f and f:IsShown() then Daylight.Run(f.Update or rawget(_G, "ProfessionsBookFrame_Update"), f) end
end

local function dress(f)
    local file = Media.WindowFile("strong")
    if on and font == file then return paint() end
    away()
    on, font = true, file
    local w, h = f:GetSize()
    f:SetSize(AT.wide * U, AT.high * U)
    undo[#undo + 1] = function() f:SetSize(w, h) end
    for key, t in pairs(page.Ground(f, AT)) do made[key] = t end
    if f.MainHelpButton then                        -- its help points at where the game has things
        f.MainHelpButton:Hide()
        undo[#undo + 1] = function() f.MainHelpButton:Show() end
    end
    for i, name in ipairs(MAIN) do main(f, panel(f, name), i) end
    for i, name in ipairs(MINOR) do minor(f, panel(f, name), i) end
    if not hooked then
        hooked = true
        if f.Update then hooksecurefunc(f, "Update", paint) else hooksecurefunc("ProfessionsBookFrame_Update", paint) end
    end
    paint()
end

local function whole(f)
    for _, list in ipairs({ MAIN, MINOR }) do
        for _, name in ipairs(list) do
            local p = panel(f, name)
            if not (p and part(p, "StatusBar") and part(p, "Rank") and part(p, "ProfessionName") and p.SpellButton1 and p.SpellButton2
                and p.missingHeader and p.missingText) then return false end
        end
    end
    return f.Update ~= nil or rawget(_G, "ProfessionsBookFrame_Update") ~= nil
end

local function settle()
    local f = rawget(_G, "ProfessionsBookFrame")
    if not wanted then return away() end
    if not (f and whole(f)) then return end
    if not Daylight.Run(dress, f) then away() end
end

-- The overview f stands in PenUltimate UI's look, or no more.
function Book.Stand(f, now)
    wanted = now
    if InCombatLockdown() then return Daylight.AfterCombat(settle, "windowprofessions") end
    settle()
end

-- Whether it is dressed now. Read only.
function Book.On() return on end

-- PenUltimate UI's pieces on region r. Read only.
function Book.Of(r) return made[r] end
