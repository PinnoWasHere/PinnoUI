-- The row of levels of a track of the game's (RewardTrackTemplates.lua) as Study 078 draws it: a leaning plate for each, gold once the player has
-- the level, a line from one to the next, and white round the picked one. A journey (WindowGuideJourney.lua) and a house (WindowHousingLevel.lua).
--
-- The game picks a level, moves the row and keeps every click.

local _, ns = ...
if not ns.ready or not ns.Daylight.Retail() then return end

local Style, Render, Geometry, Passage, Media = ns.Style, ns.Render, ns.Geometry, ns.Passage, ns.Media
local Game, C = ns.GamePage, Style.COMIC
local U, hang = Game.U, Game.Hang

local LINES = { "under", "over", "part" }
local WORDS = { "Level", "RewardName" }             -- the game's on a level
local WIDTHS = { "elementWidth", "elementSpacing", "totalWidth", "calculationWidth", "visibleRadius", "numElementsPerHalf" }

-- The row on page (GamePage.lua) by S, in reference px: shown, how many levels it shows, across the window's width, wide and high, a plate's size, x,
-- the first one's middle, y, their middle, room, what is left of the row past them, white, the picked one's line, size, their numbers', and line,
-- where the line starts from a plate's middle, its ink's height and its own. S.word(e), if there is one, gives the word on level e. S.beyond: the
-- game's last place is no level yet, and the row makes no room for it until it is picked.
function Game.Steps(page, S)
    local row, undo = {}, page.undo
    local made, sized, on, after = {}, {}, false, false
    local far = (S.across - 2 * S.x) / (S.shown - 1)

    -- The level in the row's middle: the picked one, but the ends of the row have none missing.
    local function middle(track)
        local at, n, half = track.selectedIndex or 1, track.numElements or 0, (S.shown - 1) / 2
        if S.beyond and at < n then n = n - 1 end
        if n < S.shown then return at end
        return math.max(half + 1, math.min(at, n - half + (after and 2 or 0)))
    end

    -- As the game moves the row to the picked level.
    function row.Seat(track)
        if on and track.headElement then track.headElement:SetPoint("CENTER", -(middle(track) - 1) * track.calculationWidth, 0) end
    end

    local function light(e)
        local o, v = made[e], ns.Windows.Values()
        if not (o.on and v) then return end
        local px = Geometry.Px(e, 1)
        local w, h, out = S.wide * U / px, S.high * U / px, S.white * U / px
        local lean, picked, lit = h * C.button.lean, Passage.Lit(o.pick), Passage.Lit(o)
        local fill = o.earned and Style.Toward(C.gold, C.button.mainLit, lit) or Style.Toward(C.button.fill, C.button.lit, lit)
        if picked > 0 then
            Render.CellPaint(o.white, w + 2 * out, h + 2 * out, lean, "plate", { color = C.white, alpha = picked }, { color = C.white, alpha = picked, size = 1 })
        else
            Render.CellAway(o.white)
        end
        Render.CellPaint(o.plate, w, h, lean, "plate", { color = fill, alpha = 1 }, { color = C.ink, alpha = 1, size = C.button.line })
        page.Letters(o.number, o.earned and Style.Letters(C.gold) or Style.Toward(v.quietText.color, C.white, picked))
    end

    -- Each level hangs from the one before it, so those out of sight are as wide as the rest.
    local function size(e)
        if sized[e] then return end
        sized[e] = true
        local w, h = e:GetSize()
        undo[#undo + 1] = function()
            sized[e] = nil
            e:SetSize(w, h)
        end
        e:SetSize(S.wide * U, S.high * U)
    end

    local function make(e)
        local o = { white = Render.Cell(e, "BACKGROUND", -4), plate = Render.Cell(e, "BACKGROUND", -2), number = Render.Text(e), pick = {} }
        o.white.box:SetPoint("TOPLEFT", -S.white * U, S.white * U)
        o.white.box:SetPoint("BOTTOMRIGHT", S.white * U, -S.white * U)
        o.plate.box:SetAllPoints(e)
        o.number:SetPoint("CENTER", e, "CENTER", 0, 0)
        for i, key in ipairs(LINES) do o[key] = Render.Solid(e, "BACKGROUND", i - 8) end
        made[e] = o
        for name, is in pairs({ OnEnter = true, OnLeave = false }) do
            (e.Button or e):HookScript(name, function() if o.on then Passage.Light(o, is, function() light(e) end) end end)
        end
        return o
    end

    local function dress(e, o)
        o.on = true
        ns.Daylight.Controls.DressItem(e)
        for _, edge in ipairs({ e:GetChildren() }) do page.Fade(edge) end
        page.Clear(e, { [o.white.fill] = true, [o.plate.fill] = true, [o.under] = true, [o.over] = true, [o.part] = true, [o.white.box] = true, [o.plate.box] = true })
        for _, cell in ipairs({ o.white, o.plate }) do for _, t in ipairs(cell.ink.quads) do t:SetAlpha(1) end end
        o.number:Show()
        undo[#undo + 1] = function()
            o.on = false
            for _, key in ipairs(WORDS) do if e[key] then e[key]:SetAlpha(1) end end
            o.number:Hide()
            for _, key in ipairs(LINES) do o[key]:Hide() end
            for _, cell in ipairs({ o.white, o.plate }) do Render.CellAway(cell) end
            for _, key in ipairs({ o, o.pick }) do Passage.Forget(key) end
        end
    end

    -- Level i's plate e. have: the level the player has, share: how far it is to the next one, last: the row's last line ends there, at: the picked.
    local function step(e, i, have, share, last, at)
        local o, L = made[e] or make(e), S.line
        if not o.on then dress(e, o) end
        e:SetAlpha(1)                               -- the game gives them an opacity as the row moves
        for _, key in ipairs(WORDS) do if e[key] then e[key]:SetAlpha(0) end end
        o.earned = i <= have
        Render.Face(o.number, Media.FontFile(Style.TYPE.title.font), S.size * U)
        o.number:SetText(S.word and S.word(e) or e:GetLevel())
        local from, long, mid = S.wide / 2 + L[1], far - 2 * L[1], S.high / 2
        hang(o.under, e, from, mid - L[2] / 2, long, L[2])
        hang(o.over, e, from, mid - L[3] / 2, long, L[3])
        hang(o.part, e, from, mid - L[3] / 2, math.max(long * share, 1), L[3])
        for _, key in ipairs(LINES) do o[key]:SetShown(i < last) end
        Render.Paint(o.under, C.ink, 1)
        Render.Paint(o.over, i < have and C.gold or ns.Windows.Values().quietText.color, 1)
        Render.Paint(o.part, C.white, i == have and share > 0 and 1 or 0)
        Passage.Light(o.pick, i == at, function() light(e) end)
        light(e)
    end

    -- Levels a row was filled with before it had its new size hang apart as the row now says.
    local function rehang(track)
        local all = track.Elements or {}
        for i = 2, #all do all[i]:SetPoint("LEFT", all[i - 1], "RIGHT", track.elementSpacing, 0) end
    end

    -- The game's row track at the drawing's size in window f, by the numbers it lays itself out from.
    function row.Lay(f, track)
        local was = {}
        on = true
        for _, key in ipairs(WIDTHS) do was[key] = track[key] end
        undo[#undo + 1] = function()
            on = false
            for _, key in ipairs(WIDTHS) do track[key] = was[key] end
            rehang(track)
        end
        local wide = S.across - 2 * (S.x - S.wide / 2 - S.room)
        track.elementWidth, track.elementSpacing, track.totalWidth = S.wide * U, (far - S.wide) * U, wide * U
        track.calculationWidth = far * U
        track.visibleRadius = math.ceil((track.totalWidth + track.elementWidth) / 2)
        track.numElementsPerHalf = S.shown - 1
        rehang(track)
        page.Place(track, wide, S.high + 2 * S.room, "CENTER", f, "TOPLEFT", S.across / 2 * U, -S.y * U)
        for _, key in ipairs({ "LeftButton", "RightButton", "JumpLeftButton", "JumpRightButton" }) do
            local b = track[key]
            page.Fade(b)
            b:EnableMouse(false)
            undo[#undo + 1] = function() b:EnableMouse(true) end
        end
    end

    -- The row as it stands. have: the level the player has, share: how far it is to the next one, 0 to 1, last: the last level there is, more:
    -- whether something of the game's own comes after it.
    function row.Paint(track, have, share, last, more)
        after = more
        local at, mid, half = track.selectedIndex or 1, middle(track), (S.shown - 1) / 2
        for i, e in ipairs(track:GetElements() or {}) do
            size(e)
            if math.abs(i - mid) <= half then step(e, i, have, i == have and share or 0, math.min(last, mid + half), at) end
        end
        row.Seat(track)
    end

    function row.Whole(track)
        for _, key in ipairs({ "ClipFrame", "LeftButton", "RightButton", "JumpLeftButton", "JumpRightButton", "calculationWidth" }) do
            if not track[key] then return false end
        end
        return true
    end

    -- PenUltimate UI's pieces on level e. Read only.
    function row.Of(e) return made[e] end
    return row
end
