-- Global appearance's preview of how a timer goes (Look/Ending.lua): three totems on paper tags. The middle one ends as the settings say
-- whenever one of them changed, the last one slides over, and both come back.

local _, ns = ...
if not ns.ready then return end

local AuraPaper, Ending, Geometry, Links, Media, Passage, Style = ns.AuraPaper, ns.Ending, ns.Geometry, ns.Links, ns.Media, ns.Passage, ns.Style

local EP = {}
ns.WorkspaceEndingPreview = EP

-- In px: a timer's art and the room between two of them. back: how long the gap stays closed, in s.
local ART, GAP, back = 44, 8, 0.6
local SHOWN = { { 2, "2m" }, { 1, "1s" }, { 3, "27s" } }      -- each one's element (Style.TOTEMS.elements) and time
local ENDS, FOLLOWS = 2, 3

local stage = ns.WorkspacePreview.NewStage({}, true)
local timers, wide, step
local last                      -- the settings the last draw had, as one string
local busy, again = false, false

local function look(e)
    return ns.PlayerAuras.PaperLook(function(key, d) return key == "count" and 0 or d end, { tagged = true, edge = e.lo })
end

local function place(i, share)
    local px = Geometry.Px(stage.frame, 1)
    timers[i].frame:SetPoint("TOPLEFT", stage.frame, "BOTTOMLEFT", (wide / 2 + (i - 1 - share) * step) * px, wide / 2 * px)
end

local function lay()
    if not timers then
        timers = {}
        for i in ipairs(SHOWN) do timers[i] = Ending.Picture(stage.frame) end
        for _, p in ipairs(timers) do p.frame:Show() end
    end
    for i, t in ipairs(SHOWN) do
        local e, p = Style.TOTEMS.elements[t[1]], timers[i]
        p.color = e.lo
        p.parts, p.width = AuraPaper.Pieces(look(e), ART, Media.TOTEM_SAMPLE[e.key], i == ENDS, t[2])
        p.Draw(p.parts)
        wide = p.width
        step = wide + GAP
        if not busy then place(i, 0) end
    end
    return wide + (#SHOWN - 1) * step, wide
end

local function glide(on) Passage.Light(timers, on, function(_, share) place(FOLLOWS, share) end, false, "NORMAL") end

local play
local function ready()
    busy = false
    if again and stage.frame:IsVisible() then play() end
end

play = function()
    local p, px = timers[ENDS], Geometry.Px(stage.frame, 1)
    again = false
    local lasts = Ending.Play(stage.frame, p.parts, { x = (wide / 2 + (ENDS - 1) * step) * px, y = wide / 2 * px, width = p.width, color = p.color })
    if lasts <= 0 then return end
    busy = true
    p.frame:Hide()
    C_Timer.After(lasts, function()
        glide(true)
        C_Timer.After(Passage.Seconds() + back, function()
            glide(false)
            Passage.Frame(p.frame, true)
            C_Timer.After(Passage.Seconds(), ready)
        end)
    end)
end

local function settings()
    local out = {}
    for i, key in ipairs(Links.GLOBAL_TABS.endings[1].keys) do out[i] = tostring(Links.Global(key)) end
    return table.concat(out, " ")
end

function EP.Draw(frame)
    stage.Draw(frame, lay)
    local now = settings()
    if last and last ~= now then
        if busy then again = true else play() end
    end
    last = now
end

function EP.Timers(add) for _, p in ipairs(timers or {}) do add(p.pieces[1]) end end
