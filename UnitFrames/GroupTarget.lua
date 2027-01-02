-- The outline of the member you target, on the Party and Raid tiles (docs/tasks/group-auras-default.yaml): Daylight UI's rule
-- (UnitFrames GroupParts.lua UpdateTargetMark) in a stroke of PenUltimate UI's, parallel to the member's outline and past the aggro
-- stroke. Daylight UI's own switch and color for the frame decide whether and in what color it shows, and its Accent is the class
-- color. The opacity, thickness and distance are the page's (mark.*).

local _, ns = ...
if not ns.ready then return end

local Daylight, Player, Render, Style = ns.Daylight, ns.Player, ns.Render, ns.Style

local GroupTarget = { KEYS = { "targetMark", "targetMarkColor", "targetMarkCustom" } }
ns.GroupTarget = GroupTarget

local function secret(v) return issecretvalue and issecretvalue(v) end

-- == Settings ==

local read = {}

-- Daylight UI's switch and custom color (nil for the accent) for frame scope ("party", "raid", "raid20", "raid40"), read once for
-- all the tiles one frame of the game draws.
function GroupTarget.Settings(scope)
    local now, db = GetTime(), ns.mod and ns.mod.db
    if read.at ~= now or read.db ~= db then read = { at = now, db = db, by = {} } end
    local c = read.by[scope]
    if c then return c end
    local v = {}
    for i, key in ipairs(GroupTarget.KEYS) do
        v[i] = Daylight.Setting("UnitFrames", scope .. "." .. key)
        if secret(v[i]) then v[i] = nil end
    end
    c = { on = v[1] ~= false, custom = v[2] == "custom" and type(v[3]) == "table" and v[3] or nil }
    read.by[scope] = c
    return c
end

-- == Boss: the gold arrow beside your target (Study 078) ==
--
-- A small filled wedge in the player's gold, standing to the left of whichever boss row is your
-- current target. It slides and fades in when the target lands on a row, and the same way out
-- when it leaves, off the same "is this my target" answer GroupTarget.Update already works out.

local ARROW = { w = 14, h = 16, gap = 6, travel = 10 }

-- Render.Quad's own corner order (top left, bottom left, top right, bottom right), the last two
-- collapsed to one point so the quad draws as a right-pointing triangle.
local function quadPoints(w, h)
    return { { 0, 0 }, { 0, h }, { w, h / 2 }, { w, h / 2 } }
end

-- The same triangle as three distinct points, clockwise, for Render.InkPaint's own ring.
local function ringPoints(w, h)
    return { { 0, 0 }, { w, h / 2 }, { 0, h } }
end

-- Sets f's share of light (Look/Passage.lua): its opacity and its slide toward its host both
-- read off the one share, so the fade and the slide finish together.
local function place(f, share)
    f:SetAlpha(share)
    f:ClearAllPoints()
    f:SetPoint("RIGHT", f.host, "LEFT", -ARROW.gap - ARROW.travel * (1 - share), 0)
end

local function newArrow(host)
    local f = CreateFrame("Frame", nil, host:GetParent())
    f:SetSize(ARROW.w, ARROW.h)
    f:EnableMouse(false)
    f.host = host
    local fill = Render.Area(f, "ARTWORK", 1)
    Render.Quad(fill, f, quadPoints(ARROW.w, ARROW.h), 1)
    Render.Paint(fill, Style.COMIC.gold, 1)
    local ink = Render.Ink(f, "ARTWORK", 2)
    Render.InkPaint(ink, f, ARROW.w, ARROW.h, ringPoints(ARROW.w, ARROW.h), 0, Style.COMIC.barEnd.line, Style.COMIC.ink, 1)
    place(f, 0)
    return f
end

-- Looked up at call time, not load time: Look/Passage.lua loads after this file.
local function animate(f, shown) ns.Passage.Light(f, shown, place) end

-- == The part ==

-- live: the parts a target change reaches. drawn: every part but a Settings Preview's, which its page draws.
local live, drawn = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local listen

-- The outline as a part of instance I. A fixture is the target while its targeted says so.
function GroupTarget.New(I, o)
    local D = I.description
    local P = {}
    if not D.markBox then return P end
    I.mark = P
    local view, cfg, fresh
    local arrow = D.name == "boss"

    local function scope() return I.Settings().setup or D.name end

    local function color()
        if cfg.custom then return cfg.custom end
        local own = o.fixture and ns.WorkspacePreview and ns.WorkspacePreview.OwnClass()
        return own and Style.ClassColor(own) or Style.Accent()
    end

    -- The stroke is drawn as it first shows after a layout. Outside the member it passes behind the rail, clear of the name. Moved
    -- in over the body it stands under the aggro stroke.
    local function draw()
        if fresh then return end
        local f, st = I.Frame(), I.Settings()
        local outside = st["rail.on"] == true and st["mark.offset"] >= st["mark.size"] / 2
        fresh = true
        ns.GroupHeader.Stroke(view, f, st, "mark", D.markBox(f, st), color(),
            outside and f.rail.frame:GetFrameLevel() - 1 or f.text.layer:GetFrameLevel() - 2)
    end

    function P.View() return view end

    -- Shows the outline while the unit is your target. The client can hide the answer in a match, and sets the opacity from it.
    function P.Update()
        if not (view and cfg) then return end
        local is
        if not cfg.on or not I.unit then
            is = false
        elseif o.fixture then
            is = o.fixture.targeted == true
        else
            local ok, same = Daylight.Guarded(UnitIsUnit, I.unit, "target")
            is = ok and same
        end
        if secret(is) then
            draw()
            view.layer:Show()
            if not Daylight.Guarded(view.layer.SetAlphaFromBoolean, view.layer, is, 1, 0) then view.layer:Hide() end
            if arrow then animate(arrow, false) end
            return
        end
        if is == true then
            draw()
            view.layer:SetAlpha(1)
        end
        view.layer:SetShown(is == true)
        if arrow then animate(arrow, is == true) end
    end

    function P.Layout()
        local f = I.Frame()
        if not (f and f.px and f.material) then return end
        if not view then
            view = Render.NewView(f.health, { id = I.key .. ":mark" })
            view.layer:Hide()
        end
        if arrow == true then arrow = newArrow(f.frame) end
        cfg, fresh = GroupTarget.Settings(scope()), false
        drawn[P] = not I.alone or nil
        P.Update()
    end

    P.Swap = P.Update

    function P.Start()
        if o.events == false then return end
        live[P] = true
        listen()
    end

    function P.Stop()
        live[P], drawn[P] = nil, nil
        listen()
    end

    -- Daylight UI's settings of frame changed.
    function P.Changed(frame)
        if cfg and scope() == frame then P.Layout() end
    end
    return P
end

-- == Events ==

-- One frame hears for every tile.
local events, hearing = CreateFrame("Frame"), false
events:SetScript("OnEvent", function()
    for P in pairs(live) do Daylight.Run(P.Update) end
end)

listen = function()
    local on = next(live) ~= nil
    if on == hearing then return end
    hearing = on
    if on then events:RegisterEvent("PLAYER_TARGET_CHANGED") else events:UnregisterEvent("PLAYER_TARGET_CHANGED") end
end

ns.me.On("SettingChanged", function(where, path)
    if secret(where) or secret(path) or where ~= "UnitFrames" or type(path) ~= "string" then return end
    local frame = path:match("^(%a+%d*)%.targetMark")
    if not frame then return end
    read.at = nil
    for P in pairs(drawn) do Daylight.Run(P.Changed, frame) end
end)

-- Boss (Study 078: the current target among the bosses gets a class-color outline) is retail only
-- and has no description on Forever (Boss.lua returns before Player.Describe runs there).
for _, name in ipairs({ "party", "raid", "boss" }) do
    local D = Player.UNITS[name]
    if D then
        local parts = { unpack(D.parts or {}) }
        parts[#parts + 1] = GroupTarget
        D.parts = parts
    end
end
