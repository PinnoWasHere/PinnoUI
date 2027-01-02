-- Retail's world map with its quest log, one quest, Events and Map Legend (Study 080).
--
-- - Title strip: the place shown and the places round it as tags, and the three pages as tabs.
-- - Quests: a campaign's card, a badge over each group, a quest's symbol, name, goals and tick.
-- - One quest: its words, goals and rewards, over a strip with the game's three buttons.
-- - Events: what is on now, then what comes on a line of time. Map Legend: the game's symbols in two rows.
--
-- The game keeps every frame, click, menu and tooltip. Its own drawing is at opacity 0, and PenUltimate UI's lies over it on frames of its own, each
-- piece hung from the game's row. Nothing here writes a field or sets a script on the game's frames, which would block the map in a fight:
-- the game's functions are only followed, and what the pointer is on is read each frame while the map is open.

local _, ns = ...
if not ns.ready or not ns.Daylight.Retail() then return end

local Daylight, Style, Render, Geometry, Passage, Media = ns.Daylight, ns.Style, ns.Render, ns.Geometry, ns.Passage, ns.Media
local K = ns.Windows.Kit
local C, INK, readable = Style.COMIC, Style.TRACKER, Geometry.Readable

local Map = {}
ns.WindowMap = Map

-- In the drawing's px, U units each: the drawing's side pane is 430 of them, the game's 330 units.
-- head: the title strip. tag, tab: a place's and a page's. side: where the pane's words start, wide: how long a line of them is.
local U = 330 / 430
local AT = { head = 49,
    tag = { high = 27, pad = 14, size = 19, small = 16, arrow = 16 }, tab = { high = 28, pad = 17, size = 17, gap = 4, right = 14, top = 12 },
    side = 14, wide = 376, search = { top = 14, high = 28, wide = 246 }, list = 56, page = 14,
    card = { high = 86, art = 82, lean = 0.23, symbol = 50, x = 92, name = 20, text = 15, bar = 10, gap = 46 }, section = 10,
    quest = { high = 34, symbol = 26, x = 44, name = 18, goal = 17, tick = 20, right = 40, gap = 4, under = 5 },
    foot = { high = 50, button = 32, gap = 12 }, title = 27, words = 17, goal = { high = 24, step = 28 },
    reward = { high = 62, gap = 14, icon = 48, size = 16 },
    event = { icon = 38, name = 18, text = 15, time = 42, tag = 15 }, legend = { icon = 30, name = 17, x = 48, step = 40, wide = 193, head = 41, foot = 47 } }

local on, hooked = false, false
local kept, faded, faces = {}, {}, {}               -- the game's frame -> where it stood; -> its opacity; -> its font
local ground, pages                                 -- the strip and the pane behind the pages; name -> page

local WEAK = { __mode = "k" }
local lit = setmetatable({}, WEAK)                  -- a leaf -> whether the pointer is on it

-- The drawing's own English words. Any other language has the game's.
local ENGLISH = type(GetLocale) == "function" and GetLocale():find("^en") ~= nil
local function word(ours, theirs) return ENGLISH and ours or theirs end

local function font(role)
    if role == "title" then return Media.FontFile(Style.TYPE.title.font) end
    return Media.WindowFile(role)
end

local function plain(fs)
    local s = fs and fs:GetText()
    if type(s) ~= "string" or issecretvalue and issecretvalue(s) then return "" end
    return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function pale(v) return Style.Mix(v.tab.color, C.white, 0.35) end
local function dark(c) return K.Page.Dark(c) end

-- == The game's frames, moved and faded ==

local function locked(r) return InCombatLockdown() and r.IsProtected ~= nil and r:IsProtected() end

local function note(r)
    local o = { w = r:GetWidth(), h = r:GetHeight() }
    for i = 1, r:GetNumPoints() do o[i] = { r:GetPoint(i) } end
    kept[r] = o
end

-- Frame r at these points { point, to, at, x, y }, w by h units (nil: as it is). fresh: the game has just placed it, and that is what comes back.
local function move(r, fresh, w, h, ...)
    if not r or locked(r) then return end
    if fresh or not kept[r] then note(r) end
    r:ClearAllPoints()
    for i = 1, select("#", ...) do r:SetPoint(unpack((select(i, ...)))) end
    if w then r:SetWidth(w) end
    if h then r:SetHeight(h) end
end

local function fade(r)
    if not r then return end
    if faded[r] == nil then faded[r] = r:GetAlpha() end
    r:SetAlpha(0)
end

-- The game's own text r in the window's body font.
local function face(r, size)
    if not faces[r] then faces[r] = { r:GetFont() } end
    Render.Face(r, font("body"), size * U)
end

-- == A leaf: PenUltimate UI's pieces over one row of the game's ==
--
-- A leaf is painted whole each time. Its pieces are kept by name and used again; one not named in a painting is hidden after it.

local MAKE = {
    solid = function(l, sub) return Render.Solid(l, "BACKGROUND", sub or 0) end,
    cell = function(l, sub) return Render.Cell(l, "BACKGROUND", sub or 0) end,
    tag = function(l) return Render.Placard(l, "BACKGROUND", 2) end,
    text = function(l) return Render.Text(l, "GameFontHighlight") end,
    art = function(l) return Render.Icon(l, "ARTWORK") end,
    bar = function(l)
        local b = CreateFrame("StatusBar", nil, l)
        b:EnableMouse(false)
        b:SetMinMaxValues(0, 1)
        b:SetStatusBarTexture(Media.WHITE)
        b.edge, b.back = Render.Solid(b, "BACKGROUND", -2), Render.Solid(b, "BACKGROUND", -1)
        b.back:SetAllPoints(b)
        return b
    end,
}

local AWAY = { cell = Render.CellAway, tag = Render.PlacardAway }

local function piece(l, kind, key, sub)
    local o = l.pieces[key]
    if not o then
        o = { kind = kind, r = MAKE[kind](l, sub) }
        l.pieces[key] = o
    end
    o.used = l.pass
    if not AWAY[kind] then o.r:Show() end
    return o.r
end

local function leafOn(view)
    local l = CreateFrame("Frame", nil, view)
    l:EnableMouse(false)
    l.pieces, l.pass = {}, 0
    return l
end

-- Paints leaf l with paint(l, v, ...).
local function draw(l, paint, ...)
    l.pass = l.pass + 1
    l:Show()
    paint(l, K.values, ...)
    for _, o in pairs(l.pieces) do
        if o.used ~= l.pass then
            if AWAY[o.kind] then AWAY[o.kind](o.r) else o.r:Hide() end
        end
    end
end

-- x and y from the leaf's top left, in the drawing's px.
local function at(r, l, x, y, w, h)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", l, "TOPLEFT", x * U, -y * U)
    r:SetSize(w * U, h * U)
end

local function solid(l, key, c, a, x, y, w, h, sub)
    local t = piece(l, "solid", key, sub)
    if x then at(t, l, x, y, w, h) end
    Render.Paint(t, c, a)
    return t
end

local function text(l, key, s, role, size, c, width)
    local fs = piece(l, "text", key)
    Render.Face(fs, font(role), size * U)
    fs:SetShadowOffset(0, 0)
    fs:SetText(s)
    fs:SetWordWrap(false)
    fs:SetWidth(width and width * U or 0)
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    fs:ClearAllPoints()
    Render.TextColor(fs, c, 1)
    return fs
end

-- A text whose middle is at y: from x on ("LEFT") or up to it ("RIGHT").
local function line(l, key, s, role, size, c, side, x, y, width)
    local fs = text(l, key, s, role, size, c, width)
    fs:SetPoint(side, l, "TOPLEFT", x * U, -y * U)
    fs:SetJustifyH(side)
    return fs
end

local function art(l, key, picture, size, x, y, a)
    local t = piece(l, "art", key)
    if picture then Render.GameArt(t, picture) end
    t:ClearAllPoints()
    t:SetPoint("CENTER", l, "TOPLEFT", x * U, -y * U)
    t:SetSize(size * U, size * U)
    t:SetAlpha(a or 1)
    return t
end

local LINE = { color = C.ink, alpha = 1 }
local function ink(size, a)
    LINE.size, LINE.alpha = size, a or 1
    return LINE
end

-- A leaning plate over its box, which the caller placed. most: the most px it leans.
local function plate(l, cell, c, a, most, size)
    local px = Geometry.Px(l, 1)
    local W, H = cell.box:GetWidth() / px, cell.box:GetHeight() / px
    if not (readable(W) and readable(H)) or W < 2 or H < 2 then return Render.CellAway(cell) end
    Render.CellPaint(cell, W, H, math.min(H * C.button.lean, most or H), "plate", { color = c, alpha = a }, ink(size or C.button.line, a))
end

local function box(l, key, c, x, y, w, h, most, a, sub)
    local o = piece(l, "cell", key, sub)
    at(o.box, l, x, y, w, h)
    plate(l, o, c, a or 1, most)
    return o
end

-- A bar with its leaning end, share full.
local function bar(l, key, share, c, x, y, w, h, back, dots)
    local b, E = piece(l, "bar", key), C.barEnd
    at(b, l, x, y, w, h)
    b.edge:ClearAllPoints()
    local e = Geometry.Px(l, C.button.line)
    b.edge:SetPoint("TOPLEFT", -e, e)
    b.edge:SetPoint("BOTTOMRIGHT", e, -e)
    Render.Paint(b.edge, C.ink, 1)
    Render.Paint(b.back, back, 1)
    b:SetValue(share)
    b:SetStatusBarColor(c[1], c[2], c[3])
    local high = h * U / Geometry.Px(l, 1)
    if share > 0 and share < 1 then
        Render.BarEnd(b, high, c, 1, h > 40 and AT.card.lean or E.lean, dots or E.dots, { color = C.ink, alpha = 1, size = 2 })
    else
        Render.BarEnd(b, nil)
    end
    return b
end

-- A small tag whose top right corner is at x, y.
local function chip(l, key, s, c, x, y, size)
    local fs = text(l, key .. "Word", s, "title", size, dark(c))
    local w, h = fs:GetStringWidth() / U + 20, size + 9
    box(l, key, c, x - w, y, w, h, nil, nil, 3)
    fs:SetPoint("CENTER", l, "TOPLEFT", (x - w / 2) * U, -(y + h / 2) * U)
    return w
end

-- A heading over an ink line, with a quiet word at its right.
local function section(l, v, s, right, y)
    line(l, "head", s, "title", 17, pale(v), "LEFT", 0, y, AT.wide * 0.75)
    solid(l, "headLine", v.stroke.color, 1, 0, y + 13, AT.wide, 3)
    if right then line(l, "headRight", right, "body", 16, INK.quiet, "RIGHT", AT.wide, y) end
end

-- What the pointer is on eases to its light and back. key: what the leaf shows, so a leaf given to another row takes that one's light at once.
local function shine(l, hot, key, paint)
    local other = l.of ~= key
    if not other and lit[l] == hot then return end
    l.of, lit[l] = key, hot
    Passage.Light(l, hot, paint, other)
end

-- The plate of the tab or quest picked eases in as the one before eases out. key: as shine's.
local function pick(l, chosen, key, paint)
    l.pick = l.pick or {}
    local other = l.pick.of ~= key
    l.pick.of = key
    Passage.Light(l.pick, chosen, paint, other)
end

-- == The pages' frames ==

local function view(host, over)
    local f = CreateFrame("Frame", nil, host)
    f:SetAllPoints(over)
    f:SetFrameLevel(over:GetFrameLevel() + 2)
    f:SetClipsChildren(true)
    f:EnableMouse(false)
    f.leaves = {}
    return f
end

-- The n-th leaf of view f, on the game's frame row.
local function leaf(f, n, row, x)
    local l = f.leaves[n]
    if not l then
        l = leafOn(f)
        f.leaves[n] = l
    end
    l.row = row
    l:ClearAllPoints()
    l:SetPoint("TOPLEFT", row, "TOPLEFT", (x or 0), 0)
    l:SetSize(AT.wide * U, 1)
    return l
end

local function rest(f, n)
    for i = n + 1, #f.leaves do
        local l = f.leaves[i]
        l.row, l.of, l.tick = nil, nil, nil
        Passage.Forget(l)                           -- a light still moving would paint the leaf and so show it again
        if l.pick then
            Passage.Forget(l.pick)
            l.pick.of = nil
        end
        l:Hide()
    end
end

-- The game's scroll bar b, drawn anew: PenUltimate UI's track and handle on the game's.
local function scrollbar(f, b)
    local track = type(b) == "table" and b.Track
    local thumb = type(track) == "table" and track.Thumb
    if not thumb then return end
    if not f.bar then
        f.bar = CreateFrame("Frame", nil, ground.pages)
        f.bar:EnableMouse(false)
        f.bar:SetFrameLevel(b:GetFrameLevel() + 3)
        f.bar.track, f.bar.fill = Render.Solid(f.bar, "BACKGROUND", 0), Render.Solid(f.bar, "BACKGROUND", 1)
        f.bar.track:SetPoint("TOP", track, "TOP")
        f.bar.track:SetPoint("BOTTOM", track, "BOTTOM")
        f.bar.fill:SetPoint("TOP", thumb, "TOP")
        f.bar.fill:SetPoint("BOTTOM", thumb, "BOTTOM")
    end
    fade(b)
    f.scroll, f.thumb = b, thumb
    local v, px = K.values, Geometry.Px(f.bar, 1)
    f.bar.track:SetWidth(8 * U + 2 * px)
    f.bar.fill:SetWidth(8 * U - 2 * px)
    Render.Paint(f.bar.track, v.scrollTrack.color, v.scrollTrack.alpha)
    Render.Paint(f.bar.fill, v.scroll.color, v.scroll.alpha)
end

-- == The title strip ==

local names = { "QuestsTab", "EventsTab", "MapLegendTab" }

local function strip(m, v)
    local g = ground
    if not g then
        g = CreateFrame("Frame", nil, m)
        g:SetAllPoints(m)
        g:SetFrameLevel(m:GetFrameLevel() + 1)
        g:EnableMouse(false)
        g.strip, g.under = Render.Solid(g, "BACKGROUND", 1), Render.Solid(g, "BACKGROUND", 3)
        g.pane = CreateFrame("Frame", nil, _G.QuestMapFrame)
        g.pane:SetFrameLevel(math.max(1, _G.QuestMapFrame:GetFrameLevel()))
        g.pane:EnableMouse(false)
        g.pane:SetAllPoints(_G.QuestMapFrame)
        for i, key in ipairs({ "side", "edge", "foot", "footLine" }) do g[key] = Render.Solid(g.pane, "BACKGROUND", i) end

        -- The pages stand on a frame of their own, not on the game's pages, which the game hides in one step: so a page can fade out too.

        g.pages = CreateFrame("Frame", nil, _G.QuestMapFrame)
        g.pages:SetAllPoints(_G.QuestMapFrame)
        g.pages:EnableMouse(false)
        g.tags, g.tabs = view(m, m), view(_G.QuestMapFrame, m)
        ground = g
    end
    local i, px = K.Inside(m), Geometry.Px(m, 1)
    local head, stroke = AT.head * U, v.stroke.size * px
    g.strip:ClearAllPoints()
    g.strip:SetPoint("TOPLEFT", m, "TOPLEFT", i, -i)
    g.strip:SetPoint("BOTTOMRIGHT", m, "TOPRIGHT", -i, -head)
    g.under:ClearAllPoints()
    g.under:SetPoint("TOPLEFT", g.strip, "BOTTOMLEFT", 0, stroke)
    g.under:SetPoint("BOTTOMRIGHT", g.strip, "BOTTOMRIGHT", 0, 0)
    K.TitleBar(g.strip, v.strip, v.character.titleBar, m, head - i)
    Render.Paint(g.under, v.stroke.color, v.stroke.alpha)

    -- The pane beside the map, from the map's edge to the window's.

    local Q = _G.QuestMapFrame
    g.side:ClearAllPoints()
    g.side:SetPoint("LEFT", Q, "LEFT", 0, 0)
    g.side:SetPoint("TOP", m, "TOP", 0, -head)
    g.side:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -i, i)
    g.edge:ClearAllPoints()
    g.edge:SetPoint("TOPRIGHT", g.side, "TOPLEFT", 0, 0)
    g.edge:SetPoint("BOTTOMRIGHT", g.side, "BOTTOMLEFT", 0, 0)
    g.edge:SetWidth(stroke)
    g.foot:ClearAllPoints()
    g.foot:SetPoint("BOTTOMLEFT", g.side, "BOTTOMLEFT", 0, 0)
    g.foot:SetPoint("BOTTOMRIGHT", g.side, "BOTTOMRIGHT", 0, 0)
    g.foot:SetHeight(AT.foot.high * U)
    g.footLine:ClearAllPoints()
    g.footLine:SetPoint("BOTTOMLEFT", g.foot, "TOPLEFT", 0, 0)
    g.footLine:SetPoint("BOTTOMRIGHT", g.foot, "TOPRIGHT", 0, 0)
    g.footLine:SetHeight(stroke)
    Render.Paint(g.side, v.side.color, v.side.alpha)
    Render.Paint(g.edge, v.stroke.color, v.stroke.alpha)
    Render.Paint(g.foot, v.strip.color, v.strip.alpha)
    Render.Paint(g.footLine, v.stroke.color, v.stroke.alpha)
end

-- A place's tag: the place shown on the title's, the ones round it on dark plates.
local function placeTag(l, v, b, first)
    local T, inside = AT.tag, Geometry.Px(l, 1)
    local look = first and (ns.Links.TitleTag() or { color = C.gold, alpha = 1 }) or { color = v.button.color, alpha = 1 }
    local hot = Passage.Lit(l)
    local c = first and look.color or Style.Toward(look.color, C.button.lit, hot)
    local s = plain(b.text) ~= "" and plain(b.text) or b.GetText and b:GetText() or ""
    local fs = text(l, "word", s, "title", first and T.size or T.small, first and dark(c) or C.text)
    local arrow = type(b.MenuArrowButton) == "table" and b.MenuArrowButton:IsShown()
    local lead = (first and 10 or T.pad + 4)
    local w = lead + fs:GetStringWidth() / U + (arrow and T.arrow or 0) + T.pad + T.high * C.tag.lean
    local cell = piece(l, "cell", "plate")
    at(cell.box, l, 0, 0, w, T.high)
    Render.CellPaint(cell, w * U / inside, T.high * U / inside, T.high * U * C.tag.lean / inside, first and "corner" or "tab",
        { color = c, alpha = look.alpha }, ink(first and C.tag.line or C.button.line, 1))
    fs:SetPoint("LEFT", l, "TOPLEFT", lead * U, -(T.high / 2 - 1) * U)
    if arrow then
        local t = art(l, "arrow", nil, 11, w - T.pad - T.high * C.tag.lean / 2 - 4, T.high / 2)
        t:SetTexture(Daylight.Picture("ui-chevron"))
        Render.Paint(t, first and dark(c) or C.text, 1)
    end
    return w
end

local tagged = {}                                   -- the places' buttons in their order here: the one shown first

local function places(fresh)
    local m = _G.WorldMapFrame
    local nav = m.NavBar
    if not (nav and type(nav.navList) == "table") then return end
    fade(nav)
    wipe(tagged)
    for i = #nav.navList, 1, -1 do
        if nav.navList[i]:IsShown() then tagged[#tagged + 1] = nav.navList[i] end
    end
    local more = nav.overflowButton
    if type(more) == "table" and more:IsShown() then tagged[#tagged + 1] = more end
    local inside, x = K.Inside(m), 0
    for n, b in ipairs(tagged) do
        local l = leaf(ground.tags, n, m)
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT", m, "TOPLEFT", inside + x * U, -inside)
        l.tick = function() shine(l, b:IsMouseOver() and b:IsVisible(), b, function() draw(l, placeTag, b, n == 1) end) end
        local w
        draw(l, function(...) w = placeTag(...) end, b, n == 1)
        move(b, fresh == b, w * U, AT.tag.high * U, { "TOPLEFT", m, "TOPLEFT", inside + x * U, -inside })
        local arrow = b.MenuArrowButton
        if type(arrow) == "table" then
            move(arrow, false, nil, nil, { "RIGHT", b, "RIGHT", -AT.tag.high * C.tag.lean * U / 2, 0 })
        end
        x = x + w - AT.tag.high * C.tag.lean + 2
    end
    rest(ground.tags, #tagged)
end

local function tabWord(l, v, tab)
    local T = AT.tab
    local s = type(tab.tooltipText) == "string" and tab.tooltipText or ""
    local chosen = Passage.Lit(l.pick)
    local c = Style.Toward(Style.Toward(INK.quiet, C.text, Passage.Lit(l)), dark(v.tab.color), chosen)
    local fs = text(l, "word", s, "title", T.size, c)
    local w = fs:GetStringWidth() / U + 2 * T.pad
    if chosen > 0 then box(l, "plate", v.tab.color, 0, 0, w, T.high, nil, chosen) end
    fs:SetPoint("CENTER", l, "TOPLEFT", w / 2 * U, -T.high / 2 * U)
    return w
end

-- The three tabs from the right, before the window's own two buttons.
local function tabs()
    local m, Q, T = _G.WorldMapFrame, _G.QuestMapFrame, AT.tab
    local size = m.BorderFrame.MaximizeMinimizeFrame
    local x = m:GetWidth() - (size and size:IsShown() and 48 or 26) - T.right * U
    local n = 0
    for i = #names, 1, -1 do
        local tab = Q[names[i]]
        if tab and tab:IsShown() then
            n = n + 1
            local l = leaf(ground.tabs, n, m)
            local function paint() draw(l, tabWord, tab) end
            pick(l, Q.displayMode == tab.displayMode, tab, paint)
            local w
            draw(l, function(...) w = tabWord(...) end, tab)
            x = x - w * U
            l:ClearAllPoints()
            l:SetPoint("TOPLEFT", m, "TOPLEFT", x, -T.top * U)
            l.tick = function() shine(l, tab:IsMouseOver(), tab, paint) end
            fade(tab)
            move(tab, false, w * U, T.high * U, { "TOPLEFT", m, "TOPLEFT", x, -T.top * U })
            kept[tab].level = kept[tab].level or tab:GetFrameLevel()
            tab:SetFrameLevel(m.BorderFrame:GetFrameLevel() + 5)
            x = x - T.gap * U
        end
    end
    rest(ground.tabs, n)
end

-- A quest's symbol as the tracker has it, but for a campaign's: the game's gold shield with its blue mark. state: "ready", "active", "failed".
local SHIELD = { back = "UI-QuestPoiCampaign-QuestNumber-SuperTracked", active = "UI-DailyQuestPoiCampaign-QuestBang",
    ready = "UI-DailyQuestPoiCampaign-QuestBangTurnIn" }

local function shield(l, state, size, x, y)
    local mark = SHIELD[state]
    if not (mark and C_Texture.GetAtlasInfo(SHIELD.back) and C_Texture.GetAtlasInfo(mark)) then return false end
    art(l, "shield", "atlas:" .. SHIELD.back, size * 1.4, x, y):SetDrawLayer("ARTWORK", 1)       -- its picture has room round it
    art(l, "mark", "atlas:" .. mark, size * 1.4, x, y):SetDrawLayer("ARTWORK", 2)
    return true
end

local function symbol(l, id, state, size, x, y)
    if C_QuestInfoSystem.GetQuestClassification(id) == Enum.QuestClassification.Campaign and shield(l, state, size, x, y) then return end
    local picture = Daylight.Windows.Quests.Symbol({ id = id, state = state })
    if picture then art(l, "symbol", picture, size, x, y) end
end

-- == Quests ==

local quests = {}

-- A goal's words and its number: "3/5 Relics" and "Relics: 3/5" both read "Relics" and "3 / 5".
local function goal(s)
    s = s:gsub("^%s*%-%s*", "")
    local a, b, name = s:match("^(%d+)%s*/%s*(%d+)%s+(.+)$")
    if not a then name, a, b = s:match("^(.-)%s*:%s*(%d+)%s*/%s*(%d+)%s*$") end
    if not a then return s end
    return name, a .. " / " .. b, tonumber(a), tonumber(b)
end

-- How many quests stand under each heading of the log, folded or not, and which are folded.
local function counted()
    local n, fold, head = {}, {}, nil
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local q = C_QuestLog.GetInfo(i)
        if q and q.isHeader then
            head = i
            n[i], fold[i] = 0, q.isCollapsed == true
        elseif q and head and not (q.isHidden or q.isTask) then
            n[head] = n[head] + 1
        end
    end
    return n, fold
end

local function kindOf(c, story)
    if c == story then return "story" end
    if c.questID then return type(c.Checkbox) == "table" and "quest" or "goal" end
    if type(c.campaign) == "table" then return type(c.Progress) == "table" and "campaign" or "zone" end
    if type(c.ButtonText) == "table" and type(c.CollapseButton) == "table" then return "zone" end
    return nil
end

-- The list's rows from the top as the game laid them, each { frame, kind }, a quest with its goals' lines.
local function rowsOf(contents)
    local list, of = {}, {}
    local function add(...)
        for i = 1, select("#", ...) do
            local c = select(i, ...)
            if type(c) == "table" and not (c.IsForbidden and c:IsForbidden()) and c:IsShown() then
                local kind = kindOf(c, contents.StoryHeader)
                if kind == "goal" then
                    of[c.questID] = of[c.questID] or {}
                    table.insert(of[c.questID], c)
                elseif kind and c.layoutIndex then
                    list[#list + 1] = { frame = c, kind = kind, index = c.layoutIndex }
                end
            end
        end
    end
    add(contents:GetChildren())
    table.sort(list, function(a, b) return a.index < b.index end)
    for _, r in ipairs(list) do r.goals = r.kind == "quest" and of[r.frame.questID] or nil end
    return list
end

-- The room the drawing has over a row, past the game's own.
local function roomOver(r, before)
    if not before then return 0 end
    if before.badge then return AT.card.gap end
    if r.kind ~= "quest" then return AT.section end
    return before.kind == "quest" and AT.quest.gap or 0
end

-- After the game laid its list out: each row further down by the room over it and the rows before it.
local function spread(contents)
    local list, down, before = rowsOf(contents), 0, nil
    local n, fold = counted()
    local line = contents.Separator and contents.Separator:IsShown() and contents.Separator.layoutIndex
    for _, r in ipairs(list) do
        local f = r.frame
        r.count, r.fold = n[f.questLogIndex], fold[f.questLogIndex]
        r.badge = r.kind == "campaign" and not r.fold and (r.count or 0) > 0
        down = down + roomOver(r, before) * U
        if line and before and before.index < line and line < r.index then down = down - contents.Separator:GetHeight() end
        local p, to, rel, x, y = f:GetPoint(1)
        if p and down ~= 0 and not locked(f) then
            note(f)
            f:SetPoint(p, to, rel, x, y - down)
        end
        before = r
    end
    if not locked(contents) then
        note(contents)
        contents:SetHeight(contents:GetHeight() + down)
    end
    quests.list = list
end

local function badge(l, v, s, layer, count, y, folded)
    local o = piece(l, "tag", "badge")
    local size = 17 * U
    local _, out = K.Tracker.TagSize(size, Geometry.Px(l, 1))
    local fs = text(l, "badgeWord", s, "title", 17, INK.title)
    fs:SetPoint("LEFT", l, "TOPLEFT", out * Geometry.Px(l, 1), -y * U)
    local px = Geometry.Px(l, 1)
    local wide, tall = fs:GetStringWidth(), fs:GetHeight()
    if not (readable(wide) and readable(tall)) then return end
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", l, "TOPLEFT", (out + INK.zone.lines.ink) * px, -math.floor((y * U - tall / 2) / px) * px)
    local shown = K.Tracker.ZoneTag(o, fs, size, layer)
    if not shown then Render.TextColor(fs, INK.quiet, 1) end
    local x = (wide + 2 * out * px) / U + 14
    local num = line(l, "count", count and tostring(count) or "", "title", 16, INK.quiet, "RIGHT", AT.wide - (folded and 18 or 0), y)
    local stop = AT.wide - (folded and 18 or 0) - num:GetStringWidth() / U - 12
    if stop > x then solid(l, "badgeLine", layer.color, 0.45, x, y - 1, stop - x, 3) end
    if folded then
        local t = art(l, "fold", nil, 11, AT.wide - 5, y)
        t:SetTexture(Daylight.Picture("ui-chevron"))
        Render.Paint(t, INK.quiet, 1)
        t:SetRotation(math.pi / 2)
    elseif l.pieces.fold then
        l.pieces.fold.r:SetRotation(0)
    end
end

-- A campaign's chapter now { its number, its name, how many are done, how many there are }.
local function chapter(campaign)
    local id = campaign.campaignID or type(campaign.GetID) == "function" and campaign:GetID()
    local ids = id and C_CampaignInfo.GetChapterIDs(id) or {}
    local now = id and C_CampaignInfo.GetCurrentChapterID(id)
    local done, at = 0, nil
    for i, c in ipairs(ids) do if c == now then at = i end end
    if at then done = at - 1 elseif #ids > 0 and C_CampaignInfo.GetState(id) == Enum.CampaignState.Complete then done = #ids end
    local info = now and C_CampaignInfo.GetCampaignChapterInfo(now)
    return at, info and info.name, done, #ids
end

local function card(l, v, r)
    local D, f = AT.card, r.frame
    local story = r.kind == "story"
    local layer = story and v.tracker.quests or v.tracker.campaign
    local name, under, done, all = plain(f.Text), nil, nil, nil
    if story then
        under = plain(f.Progress)
        done, all = under:match("(%d+)%s*/%s*(%d+)")
        done, all = tonumber(done), tonumber(all)
    else
        local i, title
        i, title, done, all = chapter(f.campaign)
        under = title and (i and word("Chapter " .. i .. ": ", "") or "") .. title or plain(f.Progress)
        if type(f.NextObjective) == "table" and f.NextObjective:IsShown() and f.NextObjective.Text then under = plain(f.NextObjective.Text) end
    end
    local hot = Passage.Lit(l)
    bar(l, "art", D.art / AT.wide, Style.Mix(layer.color, C.ink, 0.45), 0, 4, AT.wide, D.high, Style.Toward(v.strip.color, v.fieldOver.color, hot), 0)
    local dots = art(l, "dots", nil, 62, 31, 4 + D.high - 31)
    dots:SetDrawLayer("ARTWORK", 1)
    dots:SetTexture(Media.COMIC.corner)
    local left, right = 1, 0                        -- the corner's picture turned to the other side
    dots:SetTexCoord(left, right, 0, 1)
    dots:SetParent(l.pieces.art.r)
    Render.Paint(dots, layer.color, 0.8)
    local over = l.over
    if not over then
        over = leafOn(l)
        over:SetAllPoints(l)
        l.over = over
    end
    over:SetFrameLevel(l:GetFrameLevel() + 6)
    draw(over, function(o)
        local mid = 4 + D.high / 2
        if story or not shield(o, "active", D.symbol, 35, mid) then
            art(o, "symbol", story and "atlas:QuestNormal" or "atlas:CampaignAvailableQuestIcon", D.symbol, 35, mid)
        end
        local lore = f.LoreButton
        local wide = AT.wide - D.x - (type(lore) == "table" and lore:IsShown() and 42 or 12)
        line(o, "name", name, "title", D.name, C.text, "LEFT", D.x, 27, wide)
        line(o, "under", under, "body", D.text, INK.quiet, "LEFT", D.x, 50, AT.wide - D.x - 12)
        if done and all and all > 0 then
            bar(o, "bar", done / all, v.tracker.quests.color, D.x, 68, AT.wide - D.x - 68, D.bar, v.search.color)
            line(o, "count", done .. " / " .. all, "title", 16, C.text, "RIGHT", AT.wide - 12, 73)
        end
        if type(lore) == "table" and lore:IsShown() then
            local t = art(o, "lore", "atlas:Campaign-QuestLog-LoreBook", 26, AT.wide - 22, 26)
            t:SetAlpha(lore:IsMouseOver() and 1 or 0.8)
            move(lore, false, 26 * U, 26 * U, { "CENTER", t, "CENTER", 0, 0 })
        end
    end)
    if r.badge then badge(l, v, _G.TRACKER_HEADER_CAMPAIGN_QUESTS or "Campaign", layer, r.count, 4 + D.high + 24) end
end

-- chosen: the share of the picked quest's plate under it.
local function tick(l, v, tracked, chosen, x, y)
    local T = AT.quest.tick
    solid(l, "tickEdge", C.ink, 1, x, y, T, T, 4)
    solid(l, "tickFill", tracked and Style.Toward(v.tab.color, C.white, chosen) or v.strip.color, 1, x + 3, y + 3, T - 6, T - 6, 5)
    if tracked then
        local t = art(l, "tick", nil, T - 3, x + T / 2, y + T / 2)
        t:SetTexture(Daylight.Picture("ui-check"))
        Render.Paint(t, Style.Toward(C.white, C.ink, chosen), 1)
    end
end

local function questLeaf(l, v, r)
    local D, f = AT.quest, r.frame
    local id, mid = f.questID, 4 + AT.quest.high / 2
    local chosen = Passage.Lit(l.pick)
    local hot = Passage.Lit(l) * (1 - chosen)
    local done = C_QuestLog.IsComplete(id) == true
    local failed = C_QuestLog.IsFailed(id) == true
    if chosen > 0 then box(l, "pick", v.tab.color, -3, 4, AT.wide + 7, D.high, 9, chosen) end
    if hot > 0 then box(l, "hover", v.fieldOver.color, -3, 4, AT.wide + 7, D.high, 9, hot) end
    symbol(l, id, failed and "failed" or done and "ready" or "active", D.symbol, 21, mid)
    local c = Style.Toward(failed and Style.HARM or done and INK.ready or INK.title, dark(v.tab.color), chosen)
    local right = AT.wide - D.right
    for _, key in ipairs({ "TagTexture", "StorylineTexture" }) do
        local t = f[key]
        local kind = type(t) == "table" and t:IsShown() and t:GetAtlas() or nil
        if kind then
            art(l, key, "atlas:" .. kind, 20, right - 10, mid)
            right = right - 26
        end
    end
    if done then
        local fs = line(l, "done", _G.DONE or "Done", "strong", 17, c, "RIGHT", right, mid)
        right = right - fs:GetStringWidth() / U - 8
    end
    line(l, "name", plain(f.Text), "strong", D.name, c, "LEFT", D.x, mid, right - D.x)
    tick(l, v, f.Checkbox.CheckMark:IsShown(), chosen, AT.wide - 26, mid - D.tick / 2)

    -- The game's own goal lines, in its order down the list.

    local lines = r.goals or {}
    table.sort(lines, function(a, b) return (a:GetTop() or 0) > (b:GetTop() or 0) end)
    local on = l:GetLeft()
    for i, g in ipairs(lines) do
        local left = g:GetLeft()
        local x = left and on and (D.x * U - (left - on)) or 0
        local s, num = goal(plain(g.Text))
        local n = num and text(l, "num" .. i, num, "strong", D.goal, INK.quiet)
        if n then n:SetPoint("TOPRIGHT", g, "TOPLEFT", x + (AT.wide - D.right - D.x) * U, -D.under * U) end
        local fs = text(l, "goal" .. i, s, "strong", D.goal, INK.quiet, AT.wide - D.right - D.x - (n and n:GetStringWidth() / U + 10 or 0))
        fs:SetWordWrap(true)
        fs:SetPoint("TOPLEFT", g, "TOPLEFT", x, -D.under * U)
    end
end

local LEAVES = {
    campaign = card, story = card, quest = questLeaf,
    zone = function(l, v, r)
        local f = r.frame
        local campaign = type(f.campaign) == "table"
        local s = plain(campaign and f.Text or f.ButtonText)
        badge(l, v, s, campaign and v.tracker.campaign or v.tracker.zone, r.count, f:GetHeight() / U / 2, r.fold)
    end,
}

local function hotRow(r)
    local h = r.frame.HighlightTexture
    if r.kind == "zone" then return r.frame:IsMouseOver() and quests.view:IsMouseOver() end
    return type(h) == "table" and h:IsShown() == true
end

-- What each leaf shows, so its light goes with the row and not with the leaf.
local function keyOf(r) return r.frame.questID or r.kind .. tostring(r.frame.questLogIndex) end

function quests.paint()
    local s = _G.QuestScrollFrame
    local f = quests.view
    if not f then
        f = view(ground.pages, s)
        quests.view = f
        quests.top = leafOn(ground.pages)
        quests.top:SetFrameLevel(s:GetFrameLevel() + 3)
    end
    if not quests.list then spread(s.Contents) end
    fade(s.Contents)
    fade(s.Background)
    fade(s.BorderFrame)
    fade(s.EmptyText)
    fade(s.NoSearchResultsText)
    quests.chosen = C_SuperTrack.GetSuperTrackedQuestID()
    for n, r in ipairs(quests.list) do
        local l = leaf(f, n, r.frame)
        l:ClearAllPoints()
        l:SetPoint("LEFT", s, "LEFT", AT.side * U, 0)
        l:SetPoint("TOP", r.frame, "TOP", 0, 0)
        local function paint() draw(l, LEAVES[r.kind], r) end
        l.tick = function() shine(l, hotRow(r), keyOf(r), paint) end
        if l.of ~= keyOf(r) then
            l.of, lit[l] = keyOf(r), hotRow(r)
            Passage.Forget(l)
            Passage.Light(l, lit[l], paint, true)
        end
        pick(l, r.kind == "quest" and r.frame.questID == quests.chosen, keyOf(r), paint)
        paint()

        -- The quest's own mark on the map's list is a button, and stays under its symbol.

        local poi = r.kind == "quest" and quests.marks[r.frame.questID]
        if poi then move(poi, true, nil, nil, { "CENTER", r.frame, "TOPLEFT", l:GetLeft() - r.frame:GetLeft() + 21 * U, -(4 + AT.quest.high / 2) * U }) end
        if r.kind == "quest" then
            move(r.frame.Checkbox, false, nil, nil, { "CENTER", r.frame, "TOPLEFT", l:GetLeft() - r.frame:GetLeft() + (AT.wide - 16) * U, -(4 + AT.quest.high / 2) * U })
        end
    end
    rest(f, #quests.list)
    scrollbar(f, s.ScrollBar)

    -- Over the list: the search box, how many quests there are, and the game's own menu.

    local S, top = AT.search, quests.top
    top:ClearAllPoints()
    top:SetPoint("BOTTOMLEFT", s, "TOPLEFT", AT.side * U, 0)
    top:SetSize(AT.wide * U, 1)
    move(s.SearchBox, false, S.wide * U, S.high * U, { "TOPLEFT", _G.WorldMapFrame, "TOPLEFT", _G.QuestMapFrame:GetLeft() - _G.WorldMapFrame:GetLeft() + (AT.side + 3) * U, -(AT.head + S.top) * U })
    face(s.SearchBox, AT.words)
    if s.SearchBox.Instructions then face(s.SearchBox.Instructions, AT.words) end
    move(s.SettingsDropdown, false, nil, nil, { "RIGHT", s.SearchBox, "LEFT", (AT.wide - 3) * U, 0 })
    draw(top, function(l)
        local _, held = C_QuestLog.GetNumQuestLogEntries()
        local most = C_QuestLog.GetMaxNumQuestsCanAccept and C_QuestLog.GetMaxNumQuestsCanAccept() or nil
        local fs = text(l, "held", most and held .. " / " .. most or tostring(held), "title", 18, C.text)
        fs:SetPoint("RIGHT", s.SearchBox, "LEFT", (AT.wide - 33) * U, 0)
        local none = s.EmptyText:IsShown() and s.EmptyText or s.NoSearchResultsText:IsShown() and s.NoSearchResultsText or nil
        if none then
            local t = text(l, "none", plain(none), "body", 17, INK.quiet, AT.wide - 40)
            t:SetWordWrap(true)
            t:SetJustifyH("CENTER")
            t:SetPoint("TOP", s, "TOP", 0, -40 * U)
        end
    end)
end

function quests.tick()
    if C_SuperTrack.GetSuperTrackedQuestID() ~= quests.chosen then quests.paint() end
end

-- The marks of the quests on the list: the game's own buttons, by quest.
local function marked(contents)
    local out = {}
    for _, c in ipairs({ contents:GetChildren() }) do
        if type(c) == "table" and not (c.IsForbidden and c:IsForbidden()) and c:IsShown() and not c.layoutIndex and not c.Text and type(c.GetQuestID) == "function" then
            local id = c:GetQuestID()
            if id then out[id] = c end
        end
    end
    return out
end

-- == One quest ==

local quest = {}

local function objectives(id)
    local out, index = {}, C_QuestLog.GetLogIndexForQuestID(id)
    for i = 1, index and GetNumQuestLeaderBoards(index) or 0 do
        local s, _, done = GetQuestLogLeaderBoard(i, index)
        if s and s ~= "" then
            local name, num, a, b = goal(s)
            out[#out + 1] = { name = name, num = num, share = a and b > 0 and a / b or nil, many = b and b > 1, done = done }
        end
    end
    return out
end

-- The game's reward frames in its order: pictures with a name on cards, a sum on a line.
local function rewards()
    local R, cards, sums = _G.MapQuestInfoRewardsFrame, {}, {}
    if not (R and R:IsShown()) then return cards, sums end
    local plainOnes = { [R.XPFrame or 0] = _G.XP or "XP", [R.MoneyFrame or 0] = word("You also get", _G.MONEY or "") }
    for _, b in ipairs({ R:GetChildren() }) do
        if b:IsShown() and type(b.Name) == "table" then
            local name = plain(b.Name)
            if plainOnes[b] then
                sums[#sums + 1] = { frame = b, name = b == R.XPFrame and word("Experience", plainOnes[b]) or plainOnes[b], sum = name, gold = b == R.MoneyFrame }
            elseif name ~= "" then
                cards[#cards + 1] = b
            end
        end
    end
    table.sort(sums, function(a, b) return a.gold and not b.gold end)
    return cards, sums
end

local lights = {}                                   -- a reward's button -> what paints its card's light

local function reward(l, v, b, x, y, w, i)
    local D = AT.reward
    local edge = solid(l, "cardLine" .. i, C.ink, 1, x - 3, y - 3, w + 6, D.high + 6, 1)
    local back = solid(l, "card" .. i, v.strip.color, 1, x, y, w, D.high, 2)
    local function light(_, hot)
        Render.Paint(edge, Style.Toward(C.ink, v.tab.color, hot), 1)
        Render.Paint(back, Style.Toward(v.strip.color, v.fieldOver.color, hot), 1)
    end
    lights[b] = light
    light(b, Passage.Lit(b))
    local info = b.objectType == "item" and (b.type == "choice" and GetQuestLogChoiceInfo or GetQuestLogRewardInfo) or nil
    local rarity = info and select(4, info(b:GetID()))
    local q = rarity and { C_Item.GetItemQualityColor(rarity) } or nil
    local c = q and Style.QualityInk({ q[1], q[2], q[3] }) or C.text
    solid(l, "ring" .. i, c, 1, x + 7, y + 7, D.icon, D.icon, 3)
    local icon = type(b.Icon) == "table" and b.Icon:GetTexture()
    if icon then
        local t = art(l, "icon" .. i, nil, D.icon - 5, x + 7 + D.icon / 2, y + 7 + D.icon / 2)
        Render.SetIcon(t, icon)
        t:SetTexCoord(unpack(Render.ICON_CROP))
    end
    local name = text(l, "reward" .. i, plain(b.Name), "strong", D.size, c, w - 70)
    name:SetWordWrap(true)
    name:SetMaxLines(2)
    name:SetPoint("LEFT", l, "TOPLEFT", (x + 64) * U, -(y + D.high / 2) * U)
    local count = type(b.Count) == "table" and b.Count:IsShown() and plain(b.Count) or ""
    if count ~= "" then
        local fs = piece(l, "text", "rewardCount" .. i)
        Render.Face(fs, font("title"), 15 * U, "OUTLINE")
        fs:SetText(count)
        fs:ClearAllPoints()
        fs:SetPoint("BOTTOMRIGHT", l, "TOPLEFT", (x + 6 + D.icon) * U, -(y + 5 + D.icon) * U)
        Render.TextColor(fs, C.white, 1)
    end
    move(b, false, w * U, D.high * U, { "TOPLEFT", l, "TOPLEFT", x * U, -y * U })
end

local function page(l, v, id)
    local W, y = AT.wide, 0
    local function block(key, s, role, size, c, gap)
        if s == "" then return end
        local fs = text(l, key, s, role, size, c, W)
        fs:SetWordWrap(true)
        fs:SetSpacing(size * 0.22 * U)
        fs:SetPoint("TOPLEFT", l, "TOPLEFT", 0, -y * U)
        y = y + fs:GetStringHeight() / U + gap
    end
    local function head(key, s, right)
        y = y + 10
        line(l, key, s, "title", 17, pale(v), "LEFT", 0, y, W * 0.7)
        if right then line(l, key .. "Right", right, "body", 16, INK.quiet, "RIGHT", W, y) end
        solid(l, key .. "Line", v.stroke.color, 1, 0, y + 13, W, 3)
        y = y + 28
    end
    block("title", plain(_G.QuestInfoTitleHeader):gsub("^|H.-|h.-|h%s*", ""), "title", AT.title, C.text, 12)
    block("words", plain(_G.QuestInfoObjectivesText), "body", AT.words, INK.quiet, 14)

    local list = objectives(id)
    if #list > 0 then
        local done = 0
        for _, g in ipairs(list) do if g.done then done = done + 1 end end
        head("goals", word("Goals", _G.QUEST_OBJECTIVES or ""), ENGLISH and done .. " of " .. #list or done .. " / " .. #list)
        for i, g in ipairs(list) do
            if g.many and not g.done then
                local b = bar(l, "goalBar" .. i, g.share, v.tab.color, 3, y, W - 6, AT.goal.high, v.search.color)
                if not b.over then b.over = leafOn(b) b.over:SetAllPoints(b) end
                b.over:SetFrameLevel(b:GetFrameLevel() + 6)
                draw(b.over, function(o)
                    for key, side in pairs({ name = "LEFT", num = "RIGHT" }) do
                        local fs = line(o, key, g[key], "strong", 16, C.text, side, side == "LEFT" and 10 or W - 16, AT.goal.high / 2, side == "LEFT" and W - 90 or nil)
                        Render.Face(fs, font("strong"), 16 * U, "OUTLINE")
                    end
                end)
                y = y + AT.goal.high + 14
            else
                if g.done then
                    local t = art(l, "goalTick" .. i, nil, 18, 12, y + 10)
                    t:SetTexture(Daylight.Picture("ui-check"))
                    Render.Paint(t, INK.ready, 1)
                else
                    solid(l, "goalEdge" .. i, C.ink, 1, 4, y + 3, 14, 14, 1)
                    solid(l, "goalMark" .. i, C.gold, 1, 7, y + 6, 8, 8, 2)
                end
                local fs = text(l, "goalText" .. i, g.name .. (g.num and g.many and "  " .. g.num or ""), "body", AT.words, g.done and INK.ready or C.text, W - 32)
                fs:SetWordWrap(true)
                fs:SetPoint("TOPLEFT", l, "TOPLEFT", 32 * U, -y * U)
                y = y + math.max(AT.goal.step, fs:GetStringHeight() / U + 8)
            end
        end
        y = y + 6
    end

    local cards, sums = rewards()
    if #cards + #sums > 0 then
        local picks = 0
        for _, b in ipairs(cards) do if b.type == "choice" then picks = picks + 1 end end
        head("rewards", _G.REWARDS or "Rewards", picks > 1 and word("pick one", nil) or nil)
        local D = AT.reward
        local w = (W - 6 - D.gap) / 2
        for i, b in ipairs(cards) do
            local col = (i - 1) % 2
            reward(l, v, b, 3 + col * (w + D.gap), y, w, i)
            if col == 1 or i == #cards then y = y + D.high + D.gap end
        end
        for i, s in ipairs(sums) do
            line(l, "sum" .. i, s.name, "body", 16, INK.quiet, "LEFT", 0, y + 9)
            line(l, "sumOf" .. i, s.sum, "title", 17, s.gold and C.gold or C.text, "RIGHT", W, y + 9)
            move(s.frame, false, W * U, AT.goal.step * U, { "TOPLEFT", l, "TOPLEFT", 0, -y * U })
            y = y + AT.goal.step
        end
        y = y + 6
    end

    local story = plain(_G.QuestInfoDescriptionText)
    if story ~= "" then
        head("story", _G.QUEST_DESCRIPTION or "Description")
        block("storyWords", story, "body", AT.words, INK.quiet, 14)
    end
    return y
end

-- The three buttons on the strip: PenUltimate UI's own fill for what gives a quest up and for the main one.
local FOOT = { "AbandonButton", "ShareButton", "TrackButton" }

local function footButton(l, v, b, i)
    local hot = Passage.Lit(l)
    local live = b:IsEnabled()
    local rest = i == 1 and Style.HARM or i == 3 and v.buttonPrimary.color or v.button.color
    local to = i == 3 and C.button.mainLit or i == 1 and Style.Toward(Style.HARM, C.white, 0.15) or C.button.lit
    local c = live and Style.Toward(rest, to, hot) or v.button.color
    local w = b:GetWidth() / U
    box(l, "plate", c, 0, 0, w, AT.foot.button)
    local fs = text(l, "word", plain(b.Text or b:GetFontString()), "title", 17, live and dark(c) or v.quietText.color)
    fs:SetPoint("CENTER", l, "TOPLEFT", w / 2 * U, -AT.foot.button / 2 * U)
end

function quest.paint()
    local d, m = _G.QuestMapFrame.DetailsFrame, _G.WorldMapFrame
    local s, F, i = d.ScrollFrame, AT.foot, K.Inside(m)
    local id = d.questID
    if not id then return end
    local side, high = _G.QuestMapFrame:GetLeft() - m:GetLeft() + AT.side * U, m:GetHeight()
    local top = AT.head + AT.page + 44
    if not quest.view then
        quest.view = view(ground.pages, s)
        quest.buttons = view(ground.pages, d)
        quest.buttons:SetClipsChildren(false)
    end
    fade(s.Contents)
    for _, r in ipairs({ d.Bg, d.BorderFrame, d.SealMaterialBG, d.RewardsFrameContainer }) do fade(r) end
    move(s, false, (AT.wide + 4) * U, high - (top + F.high) * U - i - 6, { "TOPLEFT", m, "TOPLEFT", side, -top * U })

    -- The rewards stay the game's buttons, under the cards and cut off where the page is.

    local c = d.RewardsFrameContainer
    move(c, false, nil, nil, { "TOPLEFT", s, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", s, "BOTTOMRIGHT", 0, 0 })
    local l = leaf(quest.view, 1, s.Contents)
    local tall
    wipe(lights)
    draw(l, function(...) tall = page(...) end, id)
    move(s.Contents, false, nil, tall * U)
    s.Contents:SetPoint("TOPLEFT", s, "TOPLEFT", 0, 0)
    s:UpdateScrollChildRect()
    scrollbar(quest.view, s.ScrollBar)

    local back = d.BackFrame.BackButton
    move(back, false, 84 * U, 30 * U, { "TOPLEFT", m, "TOPLEFT", side, -(AT.head + AT.page) * U })
    local bw = (AT.wide + 16 - 2 * F.gap) / 3
    for n, key in ipairs(FOOT) do
        move(d[key], false, bw * U, F.button * U,
            { "BOTTOMLEFT", m, "BOTTOMLEFT", side + (n - 1) * (bw + F.gap) * U, i + (F.high - F.button) / 2 * U })
    end
    for n, b in ipairs({ d.AbandonButton, d.ShareButton, d.TrackButton, back }) do
        fade(b)
        local o = leaf(quest.buttons, n, b)
        o.tick = function() shine(o, b:IsEnabled() and b:IsMouseOver(), b, function() draw(o, footButton, b, n) end) end
        draw(o, footButton, b, n)
    end
    local o = leaf(quest.buttons, 5, back)
    draw(o, function(x) symbol(x, id, C_QuestLog.IsComplete(id) and "ready" or "active", 32, AT.wide - 16, 15) end)

    -- The game's button for the quest's place on the map lies under the symbol.

    for _, key in ipairs({ "DestinationMapButton", "WaypointMapButton" }) do
        fade(d[key])
        move(d[key], false, 34 * U, 34 * U, { "CENTER", back, "LEFT", (AT.wide - 16) * U, 0 })
    end
end

-- A reward under the pointer lights its own card. The whole page is painted again for a reward's name (the game fills it in once it has the item), and the three buttons' own states and words.
function quest.tick()
    local d, key = _G.QuestMapFrame.DetailsFrame, ""
    for _, name in ipairs(FOOT) do key = key .. tostring(d[name]:IsEnabled()) .. plain(d[name].Text or d[name]:GetFontString()) end
    local R = _G.MapQuestInfoRewardsFrame
    for _, b in ipairs(R and R:IsShown() and R.RewardButtons or {}) do
        if b:IsShown() then key = key .. plain(b.Name) end
    end
    for b, light in pairs(lights) do Passage.Light(b, b:IsMouseOver() and quest.view:IsMouseOver(), light) end
    if key == quest.key then return end
    quest.key = key
    quest.paint()
end

-- == Events ==

local events = {}

local function eventCard(l, v, r)
    local D, f, data = AT.event, r.frame, r.data
    local info, e = data.poiInfo, data.eventInfo
    local later = data.startTimeText ~= nil
    local x, H = later and D.time - 21 or 0, f:GetHeight() / U - 5
    local w = AT.wide - (later and D.time or 0)
    local mid, claimed, hot = H / 2, e.rewardsClaimed == true, Passage.Lit(l)
    if later then
        -- The line of time runs through the gaps, so the cards' own lines meet.

        local from = r.first and mid or -4
        solid(l, "timeEdge", C.ink, 1, -11, from, 10, H + 6 - from, 0)
        solid(l, "time", data.active and v.tracker.quests.color or Style.Mix(v.stripHead.color, C.white, 0.2), 1, -8, from, 4, H + 6 - from, 1)
        box(l, "stop", data.active and v.tracker.quests.color or v.button.color, -17, mid - 10, 22, 20, 6, 1, 3)
    end
    if data.active then solid(l, "white", C.white, 1, x - 5, -4, w + 10, H + 8, 1) end
    solid(l, "edge", C.ink, 1, x - 3, -2, w + 6, H + 4, 2)
    solid(l, "fill", Style.Toward(claimed and v.body.color or v.strip.color, v.fieldOver.color, math.max(hot, data.active and 1 or 0)), 1, x, 1, w, H - 2, 3)
    if data.active then
        local t = piece(l, "solid", "dots", 4)
        t:SetTexture(Media.COMIC.corner)
        at(t, l, x + w - H, 1, H - 2, H - 2)
        Render.Paint(t, v.stage.color, 0.7)
    end
    if info.atlasName then art(l, "icon", "atlas:" .. info.atlasName, D.icon, x + 30, mid, claimed and 0.6 or 1) end
    local zone = C_EventScheduler.GetEventZoneName(info.areaPoiID) or ""
    line(l, "name", info.name or "", "strong", D.name, claimed and INK.quiet or C.text, "LEFT", x + 62, mid - 9, w - 62 - (e.hasReminder and 34 or 10))
    line(l, "zone", zone, "body", D.text, INK.quiet, "LEFT", x + 62, mid + 11, w - 150)
    if e.hasReminder then art(l, "bell", "atlas:event-scheduler-reminder-icon", 20, x + w - 16, mid - 10) end
    if later then
        local now = data.active and word("Now", data.startTimeText) or data.startTimeText
        chip(l, "at", now, data.active and v.tracker.quests.color or C.paper, x + w + 5, H - D.tag - 8, D.tag)
    elseif claimed then
        chip(l, "at", _G.DONE or "Done", INK.ready, x + w - 14, mid - 13, 16)
    end
end

local function eventHead(l, v, r)
    local f, s, right = r.frame, plain(r.frame.Label), nil
    if r.head == "on" then s, right = word("On now", s), r.count
    elseif r.head == "coming" then s, right = word("Coming up", s), word("today", nil)
    elseif r.head == "date" and ENGLISH then
        local t = date("*t", time() + 86400)
        if r.data.date and t.yday == r.data.date.yday then s = "Tomorrow" end
    end
    section(l, v, s, right, f:GetHeight() / U / 2 - 2)
end

local function eventNote(l, _, r)
    line(l, "note", plain(r.frame.Label), "body", 16, INK.quiet, "LEFT", 0, r.frame:GetHeight() / U / 2, AT.wide)
end

-- The page's rows from the top: what the game's own list holds.
local function eventRows(box)
    local list = {}
    box:ForEachFrame(function(f, node)
        local data = type(node) == "table" and node.GetData and node:GetData() or node
        if type(data) == "table" and f:IsShown() then list[#list + 1] = { frame = f, data = data } end
    end)
    table.sort(list, function(a, b) return (a.frame:GetTop() or 0) > (b.frame:GetTop() or 0) end)
    local first = true
    for i, r in ipairs(list) do
        local f, d = r.frame, r.data
        if d.eventInfo then
            r.paint = eventCard
            if d.startTimeText then r.first, first = first, false end
        elseif d.date then
            r.paint, r.head, first = eventHead, "date", true
        elseif type(f.Label) == "table" and (d.numTodayEvents or d.entryCount) then
            r.paint, r.head = eventHead, d.numTodayEvents and "coming" or "on"
            r.count = d.entryCount
        else
            r.paint = eventNote
        end
        r.key = d.eventInfo and d.eventInfo.eventKey or d.eventInfo and d.poiInfo.areaPoiID or i
    end
    return list
end

function events.paint()
    local e = _G.QuestMapFrame.EventsFrame
    local box = e.ScrollBox
    events.view = events.view or view(ground.pages, box)
    for _, r in ipairs({ box, e.BorderFrame, e.TitleText }) do fade(r) end
    for _, r in ipairs({ e:GetRegions() }) do fade(r) end       -- the game left a plain yellow one behind its list
    local f, list = events.view, eventRows(box)
    for n, r in ipairs(list) do
        local l = leaf(f, n, r.frame, r.data.startTimeText and 0 or 2)
        l.tick = function()
            local hot = r.data.eventInfo ~= nil and r.frame:IsMouseOver() and f:IsMouseOver()
            shine(l, hot, r.key, function() draw(l, r.paint, r) end)
        end
        draw(l, r.paint, r)
    end
    rest(f, #list)
    if box.EmptyText and box.EmptyText:IsShown() then
        local l = leaf(f, 1, box)
        draw(l, function(o)
            local fs = text(o, "none", plain(box.EmptyText), "body", 17, INK.quiet, AT.wide - 40)
            fs:SetWordWrap(true)
            fs:SetPoint("TOPLEFT", o, "TOPLEFT", 20 * U, -40 * U)
        end)
    end
    scrollbar(f, e.ScrollBar)
end

-- == Map Legend ==

local legend = {}

local function legendRow(l, v, b)
    local D, W, H = AT.legend, AT.legend.wide - 9, AT.legend.step - 4
    local hot = Passage.Lit(l)
    if hot > 0 then box(l, "pick", v.tab.color, -2, 1, W, H - 2, nil, hot) end
    for _, key in ipairs({ "IconBack", "Icon" }) do
        local t = b[key]
        local atlas = type(t) == "table" and t:IsShown() and t:GetAtlas()
        if atlas then
            local mark = art(l, key, "atlas:" .. atlas, D.icon, 23, H / 2)
            mark:SetDrawLayer("ARTWORK", key == "Icon" and 2 or 1)
            local w, h = t:GetSize()
            if readable(w) and readable(h) and w > 0 and h > 0 then
                local k = key == "IconBack" and 1.25 or 1
                mark:SetSize(D.icon * U * k * math.min(1, w / h), D.icon * U * k * math.min(1, h / w))
            end
        end
    end
    line(l, "name", b.nameText or plain(b.ButtonText), "strong", D.name, Style.Toward(C.text, dark(v.tab.color), hot), "LEFT", D.x, H / 2, W - D.x - 4)
end

function legend.paint()
    local g = _G.QuestMapFrame.MapLegend
    local s = g.ScrollFrame
    legend.view = legend.view or view(ground.pages, s)
    for _, r in ipairs({ s.ScrollChild, s.Background, g.BorderFrame, g.TitleText }) do fade(r) end
    local f, n, D, y = legend.view, 0, AT.legend, 16
    for _, c in ipairs({ s.ScrollChild:GetChildren() }) do
        if c:IsShown() and type(c.TitleText) == "table" then
            n = n + 1
            local top, i = y, 0
            draw(leaf(f, n, s.ScrollChild, AT.side * U), function(l, v) section(l, v, plain(c.TitleText), nil, top) end)
            for _, b in ipairs({ c:GetChildren() }) do
                if b:IsShown() and type(b.Icon) == "table" then
                    move(b, false, (D.wide - 5) * U, (D.step - 4) * U,
                        { "TOPLEFT", s.ScrollChild, "TOPLEFT", (AT.side + i % 2 * D.wide) * U, -(y + D.head + math.floor(i / 2) * D.step - D.step / 2 + 2) * U })
                    i = i + 1
                    n = n + 1
                    local l = leaf(f, n, b)
                    l.tick = function()
                        local hot = b:IsMouseOver() and f:IsMouseOver() or type(b.IsHighlightLocked) == "function" and b:IsHighlightLocked() == true
                        shine(l, hot, b, function() draw(l, legendRow, b) end)
                    end
                    draw(l, legendRow, b)
                end
            end
            y = y + D.head + (math.ceil(i / 2) - 1) * D.step + D.foot
        end
    end
    rest(f, n)
    if y ~= legend.high then
        legend.high = y
        move(s.ScrollChild, false, nil, y * U)
        s.ScrollChild:SetPoint("TOPLEFT", s, "TOPLEFT", 0, 0)
        s:UpdateScrollChildRect()
    end
    scrollbar(f, s.ScrollBar)
end

-- == On and off ==

pages = { quests = quests, quest = quest, events = events, legend = legend }

local function openPage()
    local Q = _G.QuestMapFrame
    if not Q:IsVisible() then return nil end
    if Q.DetailsFrame:IsVisible() then return "quest" end
    if _G.QuestScrollFrame:IsVisible() then return "quests" end
    if Q.EventsFrame:IsVisible() then return "events" end
    if Q.MapLegend:IsVisible() then return "legend" end
end

local shownPage                                     -- the page painted last
local due = {}                                      -- what the game filled again since: a page's name, "strip"

-- The three lists start under the title strip.
local function lower()
    local m, Q = _G.WorldMapFrame, _G.QuestMapFrame
    local from = m:GetTop() - Q.ContentsAnchor:GetTop()
    move(_G.QuestScrollFrame, false, nil, nil, { "TOPLEFT", Q.QuestsFrame, "TOPLEFT", 0, from - (AT.head + AT.list) * U },
        { "BOTTOMRIGHT", Q.QuestsFrame, "BOTTOMRIGHT", 0, 0 })
    for _, f in ipairs({ Q.EventsFrame, Q.MapLegend }) do
        move(f, false, nil, nil, { "TOPLEFT", Q.ContentsAnchor, "TOPLEFT", 0, from - (AT.head + AT.page) * U },
            { "BOTTOMRIGHT", Q.ContentsAnchor, "BOTTOMRIGHT", -22, 0 })
    end
end

local function whole()
    local m, Q, s = _G.WorldMapFrame, _G.QuestMapFrame, _G.QuestScrollFrame
    if not (m and Q and s and s.Contents and s.SearchBox and s.SettingsDropdown and s.EmptyText and s.NoSearchResultsText) then return false end
    local d = Q.DetailsFrame
    if not (d and d.ScrollFrame and d.BackFrame and d.BackFrame.BackButton and d.RewardsFrameContainer) then return false end
    for _, key in ipairs(FOOT) do if not d[key] then return false end end
    for _, key in ipairs(names) do if not Q[key] then return false end end
    return Q.ContentsAnchor and Q.QuestsFrame and Q.EventsFrame and Q.EventsFrame.ScrollBox and Q.MapLegend and Q.MapLegend.ScrollFrame
        and m.BorderFrame and m.NavBar and true or false
end

local function follow()
    if hooked then return end
    hooked = true
    local s, Q = _G.QuestScrollFrame, _G.QuestMapFrame

    -- The game lays its list out in one go. The rows go to their places in the same moment, so none is seen where it does not belong.

    hooksecurefunc(s.Contents, "Layout", function(contents)
        if not on then return end
        Daylight.Run(function()
            for r in pairs(kept) do if r:GetParent() == contents and r ~= s then kept[r] = nil end end
            quests.marks = marked(contents)
            spread(contents)
        end)
        if s:IsVisible() then Daylight.Run(quests.paint) else due.quests = true end
    end)
    hooksecurefunc("QuestMapFrame_ShowQuestDetails", function() due.quest = true end)
    if type(QuestInfo_Display) == "function" then hooksecurefunc("QuestInfo_Display", function() due.quest = true end) end
    if type(Q.EventsFrame.Refresh) == "function" then hooksecurefunc(Q.EventsFrame, "Refresh", function() due.events = true end) end
    if type(Q.ValidateTabs) == "function" then hooksecurefunc(Q, "ValidateTabs", function() due.strip = true end) end
    if type(Q.SetDisplayMode) == "function" then hooksecurefunc(Q, "SetDisplayMode", function() due.strip = true end) end
    if type(NavBar_AddButton) == "function" then
        hooksecurefunc("NavBar_AddButton", function(nav)
            if on and nav == _G.WorldMapFrame.NavBar then
                local list = nav.navList
                due.strip, due.fresh = true, list[#list]
                if #list > 0 then note(list[#list]) end
            end
        end)
    end
    for _, name in ipairs({ "NavBar_Reset", "NavBar_ClearTrailingButtons" }) do
        if type(_G[name]) == "function" then
            hooksecurefunc(name, function(nav) if nav == _G.WorldMapFrame.NavBar then due.strip = true end end)
        end
    end
end

local function lay()
    local m = _G.WorldMapFrame
    strip(m, K.values)
    places(due.fresh)
    due.fresh = nil
    if _G.QuestMapFrame:IsVisible() then
        tabs()
        lower()
    end
    local help = m.BorderFrame.Tutorial
    if help then
        fade(help)
        help:EnableMouse(false)                     -- its help points at where the game has things
    end
end

-- PenUltimate UI's drawing and the game's own change places in one step: in a fade the two would lie over each other.
local function showGround(shown)
    for _, f in ipairs({ ground, ground.pane, ground.tags, ground.tabs, ground.pages }) do f:SetShown(shown) end
end

local function scrolls(f) return f.thumb:IsVisible() and f.scroll:IsShown() end

-- A page's frame f comes or goes with its page. first: the map only just opened, so f is there at once.
local function turn(f, shown, first)
    if not f then return end
    local new = shown and Passage.Shown(f)          -- made in this step, so it has not come yet
    Passage.Frame(f, shown)
    if first then Passage.End(f) elseif new then Passage.In(f) end
end

local coming = {}                                   -- a frame of the game's -> { own: its opacity }, while it fades in

-- Fades in the game's own frame r by its opacity alone. Passage.In would hang an animation and its script on it.
local function come(r)
    local key = coming[r]
    if not key then
        key = { own = r:GetAlpha() }
        coming[r] = key
    end
    Passage.Forget(key)
    if Passage.Moves() then r:SetAlpha(0) end
    Passage.Light(key, true, function(_, share)
        r:SetAlpha(key.own * share)
        if share == 1 then coming[r] = nil end
    end, false, "NORMAL")
end

-- One page's frames fade out while the next one's fade in.
local function turnPage(now, first)
    for name, p in pairs(pages) do
        local f = p.view
        turn(f, name == now, first)
        if f and f.bar then turn(f.bar, name == now and scrolls(f), first) end
    end
    turn(quests.top, now == "quests", first)
    turn(quest.buttons, now == "quest", first)
    turn(ground.foot, now == "quest", first)
    turn(ground.footLine, now == "quest", first)

    -- The game's own search box and menu go with its page in one step, so they only fade in.

    if now == "quests" and not first then
        come(_G.QuestScrollFrame.SearchBox)
        come(_G.QuestScrollFrame.SettingsDropdown)
    end
end

local function away()
    if not on then return end
    on, shownPage = false, nil
    for r, a in pairs(faded) do r:SetAlpha(a) end
    wipe(faded)
    for r, o in pairs(kept) do
        r:ClearAllPoints()
        for _, p in ipairs(o) do r:SetPoint(unpack(p)) end
        r:SetSize(o.w, o.h)
        if o.level then r:SetFrameLevel(o.level) end
    end
    wipe(kept)
    for r, o in pairs(faces) do if o[1] then Render.Face(r, unpack(o)) end end
    wipe(faces)
    quests.list, legend.high = nil, nil
    local help = _G.WorldMapFrame.BorderFrame.Tutorial
    if help then help:EnableMouse(true) end
    if ground then showGround(false) end
end

local function ticks(f)
    for _, l in ipairs(f and f.leaves or {}) do if l.row and l.tick then l.tick() end end
end

local function step()
    if not on then
        on = true
        follow()
        quests.marks = marked(_G.QuestScrollFrame.Contents)
        due.strip = true
        lay()
        showGround(true)
    end
    if due.strip then
        due.strip = nil
        lay()
    end
    local now = openPage()
    if now ~= shownPage then
        local first = shownPage == nil
        shownPage = now
        due.strip = nil
        lay()
        if now then
            due[now] = nil
            pages[now].paint()
        end
        turnPage(now, first)
    elseif now and due[now] then
        due[now] = nil
        pages[now].paint()
    end
    if now and pages[now].tick then pages[now].tick() end
    if now then ticks(pages[now].view) end
    if now == "quest" then ticks(quest.buttons) end
    if now then ticks(ground.tabs) end
    ticks(ground.tags)
    local f = now and pages[now].view
    if f and f.bar then Passage.Frame(f.bar, scrolls(f)) end
end

-- Daylight UI's own journal covers the game's quest log when the player turned it on.
local function covered() return Daylight.Setting("Quests", "journal") == true end

local failed = false                                -- it met an error: the game's own look stays until the next change of a setting

local function wanted() return K.On() and K.Wanted("map") and whole() and not covered() end

local function update()
    if failed then return end
    if not wanted() then return away() end
    if Daylight.Run(step) then return end
    failed = true
    away()
end

local driver                                        -- on the map, so nothing runs while it is closed

-- Brings the map in line with the windows' switches and colors.
function Map.Sync()
    if not driver and _G.WorldMapFrame then
        driver = CreateFrame("Frame", nil, _G.WorldMapFrame)
        driver:SetScript("OnUpdate", update)

        -- A script of ours that runs inside the map's own Hide taints it. A hook on the map does not.

        _G.WorldMapFrame:HookScript("OnHide", function() shownPage = nil end)
    end
    failed = false
    if on and not wanted() then return away() end
    for _, key in ipairs({ "strip", "quests", "quest", "events", "legend" }) do due[key] = true end
end

-- Whether the map wears PenUltimate UI's look now, and page's view ("quests", "quest", "events", "legend"). Read only.
function Map.On() return on end
function Map.Page() return shownPage end
function Map.View(name) return pages[name] and pages[name].view end
function Map.Tabs() return ground and ground.tabs, ground and ground.tags end
