-- The shared window look's buttons everywhere Daylight UI draws one (D19, part 2; docs/tasks/global-controls.yaml): its own windows, the game's
-- windows and addons its Skins dress, and its plugins. It is on with every other box (Shells.lua), behind windows.otherOn.
--
-- The housing is the 14 windows' own (Windows.lua drawButton) with their values: background, border, the primary action's top edge and the
-- hover edge and tint, as textures of the button. Daylight UI's outline, band and fill are hidden under it. Its hover trace and glow stay
-- out while PenUltimate UI moves the button (ButtonMotion.lua), and else take the hover edge's color (Buttons.Ink). Its words, icon, sounds and clicks stay. No script or frame of PenUltimate UI's sits on a
-- button, so it may run in a fight and on a protected one.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style = ns.Daylight, ns.Style
local DS, DW, DB = Daylight.Shells, Daylight.Windows, Daylight.Buttons
local Shells = ns.Shells
local K = ns.Windows.Kit
local guard = Daylight.Fit.Guard("buttons")
local Motion = ns.ButtonMotion

local WindowButtons = {}
ns.WindowButtons = WindowButtons

-- == What is left out ==
--
-- One row a reason, the first that matches. names: patterns for the global name of a frame the button sits in. test(d, chain): anything else.
-- kinds: the row is for these of WindowControls.lua's controls alone. held(): it counts only while this holds.

local function windowOff(_, chain)
    local id = Shells.Window(chain)
    return id ~= nil and not ns.Switch("windows." .. Style.WindowSwitch(id), true)
end

WindowButtons.CHAT = { field = true, tab = true }

local function forbidden(_, chain) return Daylight.Controls.Forbidden(chain.top) end

-- Whether another plugin draws window tab d, one of its window's list (Windows/Frame.lua Win.Tabs).
local function claimed(d, chain)
    local list = chain[2] and rawget(chain[2], "tabs")
    return type(list) == "table" and tContains(list, d.frame) and DW.Claimed("tabs") ~= false
end

local function byWindows(d)
    return K.HasButton(d.frame) or K.HasField(d.frame) or d.kind == "tab" and K.HasTab(d.frame)
end

WindowButtons.LEFT_OUT = {
    { id = "forbidden", why = "The client keeps it, or a frame it sits in, from addons.", test = forbidden },
    { id = "drawn", why = "Windows.lua or WindowLists.lua draws it: a footer button, field, chip or tab of one of the 14 windows.", test = byWindows },
    { id = "window", why = "In one of the 14 windows whose own switch is off.", test = windowOff },
    { id = "claimed", why = "Another plugin draws the windows' tabs.", kinds = { tab = true }, test = claimed },
    { id = "own", why = "PenUltimate UI's own frames, and the samples in its settings.", names = { "^PenUltimateUI" } },
    { id = "options", why = "Daylight UI's settings and setup keep its own controls.", names = { "^DaylightUIOptions$", "^DaylightUIInstaller$" } },
    { id = "chat", why = "While PenUltimate UI's chat is drawn, it hides these or draws them itself.", kinds = WindowButtons.CHAT,
        names = { "^DaylightUIChat$", "^DaylightUIChatPanel", "^DaylightUIChatSide" }, but = Shells.Whisper,
        held = function() return ns.ChatPanel.State() == "taken" end },
}

local function matches(row, d, chain)
    if row.kinds and not row.kinds[d.kind] or row.held and not row.held() or row.but and row.but(chain) then return false end
    for _, p in ipairs(row.names or {}) do
        for _, name in ipairs(chain.names) do if name:find(p) then return true end end
    end
    return row.test ~= nil and row.test(d, chain)
end

local WEAK = { __mode = "k" }
local on = false
local values                                        -- the shared look (Windows.Values)
local known = setmetatable({}, WEAK)                -- the frame a button's look is on -> its record (add)
local ofShell = setmetatable({}, WEAK)              -- a Kit shell -> its record

-- A close button takes PenUltimate UI's X while the windows' look is on and nothing leaves its button out.
DB.Crosses(function(b, x)
    local r = { d = { frame = b } }
    Motion.Cross(b, x, function() return on and WindowButtons.LeftOut(r) == nil end)
end)

-- The row that leaves a button's record out now, or nil. A button moved to another parent is told anew.
-- only: the ids of the rows to ask (nil: all).
local function why(r, only)
    local frame = r.d.frame
    if not (r.chain and DS.SameChain(frame, r.chain)) then r.chain = DS.Chain(frame) end
    for _, row in ipairs(WindowButtons.LEFT_OUT) do
        if (only == nil or only[row.id]) and matches(row, r.d, r.chain) then return row end
    end
    return nil
end

-- The same answer for any record { d = { frame } }: Daylight UI's other controls (WindowControls.lua) ask here too.
WindowButtons.LeftOut = why

-- Read only: the row that leaves the button on frame b out, whether it wears the look, its housing's pieces, and how many wear it.
function WindowButtons.Why(b) return known[b] and why(known[b]) end
function WindowButtons.On(b) return known[b] ~= nil and known[b].on == true end
function WindowButtons.Housing(b) return known[b] and known[b].o end
function WindowButtons.Dressed()
    local n = 0
    for _, r in pairs(known) do if r.on then n = n + 1 end end
    return n
end

-- == One button ==

local hears, again

-- By the name of a window the button is in. air: units left free over and under the housing, for the game menu stacks its buttons with no
-- gap; they stay where the game puts them.
WindowButtons.WAYS = { GameMenuFrame = { air = 3 } }

local fills = setmetatable({}, WEAK)                -- a button of a game window's page -> what gives its fill

-- Button b's fill is what tone(live) gives, { color, alpha }, or nil for the shared look's. False: its page draws the whole button.
function WindowButtons.Fill(b, tone)
    fills[b] = tone
    if known[b] and known[b].on then again(known[b]) end
end

-- Whether button b's page draws the whole of it.
function WindowButtons.Owned(b) return fills[b] ~= nil and fills[b](true) == false end

local function draw(r)
    r.live, r.main = DB.State(r.d)
    local tone = fills[r.d.frame]
    r.o.over, r.unit = r.over, DB.Unit(r.d)
    local way
    for _, name in ipairs(r.chain and r.chain.names or {}) do way = way or WindowButtons.WAYS[name] end
    r.o.air = way and way.air
    local fill = tone and tone(r.live)
    if fill == false then
        K.ClearButton(r.o)
        DB.Ink(r.d.frame, r.d.trace, values.lit.color, true, true)
        return DB.Wash(r.d, true, r.over)
    end
    K.DrawButton(r.d.frame, r.o, values, r.live, r.main, fill or nil)
    DB.Ink(r.d.frame, r.d.trace, values.lit.color, r.o.leans, r.o.moves)
    DB.Wash(r.d, r.o.moves, r.o.hot)
end

local function give(r)
    r.on = false
    K.ClearButton(r.o)
    DB.Ink(r.d.frame, r.d.trace)
    DB.Wash(r.d, false)
    for i, t in ipairs(r.d.pieces) do
        if r.hid[i] then t:Show() end
        r.hid[i] = nil
    end
end

local function dress(r)
    r.o = r.o or K.ButtonPieces(r.d.frame, {})
    r.on = true
    for i, t in ipairs(r.d.pieces) do
        if t:IsShown() then
            t:Hide()
            r.hid[i] = true
        end
    end

    -- A button that cannot be drawn is never left bare.
    if not guard(draw, r) then give(r) end
end

-- A button in line with its answer, drawn again when it wears the look.
local function bring(r)
    if why(r) == nil then return dress(r) end
    if r.on then give(r) end
end

-- == The next frames ==
--
-- A button just made is asked again on the next frame, for its maker can put it in a window after. A hidden one waits its turn, EACH a frame,
-- since nothing tells when it shows. The buttons made before the hooks are looked for among the game's frames, SEARCH a frame, once a
-- session, and WindowControls.lua's fields, chips and tabs with them.

WindowButtons.EACH, WindowButtons.SEARCH = 20, 1000

local queue = {}
local due, rescaled = false, false
local searched, at = false, nil                     -- the search is over; the frame it goes on after
local stop, settle

local function wake()
    if due then return end
    due = true
    C_Timer.After(0, settle)
end

local function later(r)
    queue[r] = true
    wake()
end

-- f: bring, or draw for a button whose answer stands.
local function soon(r, f)
    if K.Visible(r.d.frame) then guard(f, r) else later(r) end
end

local function add(d)
    local r = known[d.frame]
    if not r then
        r = { d = d, on = false, over = false, hid = {} }   -- hid: the pieces Daylight UI last asked to show; o: PenUltimate UI's pieces, once drawn
        known[d.frame] = r
        if d.shell then ofShell[d.shell] = r end
        DB.Watch(d, hears)
    end
    return r
end

local function found(d)
    if d.kind then return ns.WindowControls.Found(d) end
    if not known[d.frame] then later(add(d)) end
end

local function resize(r)
    if r.on and r.unit ~= DB.Unit(r.d) then soon(r, draw) end
end

settle = function()
    due = false
    if not on then return end
    if not DB.Fits() then return stop() end
    if rescaled then
        rescaled = false
        for _, r in pairs(known) do guard(resize, r) end
    end
    local n = 0
    for r in pairs(queue) do
        queue[r], r.chain = nil, nil
        guard(bring, r)
        n = n + 1
        if n == WindowButtons.EACH then break end
    end
    if not searched then
        local _, last = guard(DB.Search, at, WindowButtons.SEARCH, found)
        searched, at = last == nil, last
    end
    if not searched or next(queue) then wake() end
end

-- Whether every frame of the game was asked. Read only.
function WindowButtons.Searched() return searched end

-- == What Daylight UI tells ==
--
-- The hooks last the session. While the look is off they only note the buttons made and the pointer.

-- True while on, with the part's fit asked again.
local function heard()
    if on and not DB.Fits() then stop() end
    return on
end

again = function(r)
    if r.on and heard() then guard(bring, r) end
end

local function stated(d)
    local r = known[d.frame]
    if not (r and r.on) then return end
    local live, main = DB.State(d)
    if live ~= r.live or main ~= r.main then again(r) end
end

hears = {
    made = function(d)
        local r = add(d)
        if not heard() then return end
        guard(bring, r)
        later(r)
    end,
    painted = function(d)
        local r = known[d.frame]
        r.hid[d.again] = nil
        again(r)
    end,
    stated = stated,
    over = function(d, hot)
        local r = known[d.frame]
        if r.over == hot then return end
        r.over = hot
        again(r)
    end,
    toned = function(b) if known[b] then stated(known[b].d) end end,

    -- A Kit button's border changes as it is turned on or off, and with no hover trace also as the pointer comes and goes.
    boxed = function(shell, hot)
        local r = ofShell[shell]
        if not r then return end
        DB.WatchTrace(r.d, hears.over)
        if not r.d.trace then hears.over(r.d, hot) end
        stated(r.d)
    end,
    scaled = function()
        if not on then return end
        rescaled = true
        wake()
    end,
}

for name, f in pairs(hears) do hears[name] = Daylight.Fit.Heard("buttons", f) end

-- Windows.lua takes button b over: Daylight UI's pieces show again first, so they are noted as Daylight UI had them.
function WindowButtons.Leave(b)
    local r = known[b]
    if r and r.on then give(r) end
end

-- == The trace and glow of a button Windows.lua draws ==
--
-- In a fight Daylight UI tells a module of a switch only after it (Core.lua 1050), so the housing stays till then. The colors go at once, so
-- only in a fight are the settings asked.

local drawn = setmetatable({}, WEAK)                -- button -> true while Windows.lua's housing shows on it
local listen

local function switchedOff(b) return not ns.ModuleOn("windows") or windowOff(nil, DS.Chain(b)) end

-- Windows.lua drew its housing on button b with slanted ends (leans) or square ones, or hid it (shows false).
function WindowButtons.Light(b, shows, leans)
    listen()
    drawn[b] = shows and (leans and "leans" or true) or nil
    local own = shows and not (InCombatLockdown() and switchedOff(b))
    DB.Ink(b, b.trace, own and ns.Windows.Values().lit.color or nil, leans, Motion.On())
end

-- == On and off ==

stop = function()
    on, queue = false, {}
    for _, r in pairs(known) do if r.on then guard(give, r) end end
    Motion.Crosses()
end

local function wanted()
    return ns.ModuleOn("windows") and ns.Switch("windows.otherOn", true) and ns.Windows.Values() ~= nil and DB.Available()
end

-- Daylight UI holds a module's own setting callback until a fight ends (Core.lua 1050). It fires SettingChanged at once, so off is heard here:
-- every button's, or those of one window whose switch went off. So is the color of the trace and glow. A window of Daylight UI's takes its own
-- scale from its module's setting, the UI scale and Daylight UI's own bring a StyleChanged.
local followed, listening = false, false

local function rescale() DB.AfterScale(hears.scaled) end

local LIT = { ["windows.litColor"] = true, ["windows.litSource"] = true }

local function isSwitch(path) return path == "enabled" or path == "windows.enabled" or path:find("^windows%.%a+On$") ~= nil end

local function lightDrawn()
    for b, how in pairs(drawn) do guard(WindowButtons.Light, b, true, how == "leans") end
end

local function relight()
    ns.Windows.Reread({ lit = true })
    lightDrawn()
    for _, r in pairs(known) do if r.on then guard(DB.Ink, r.d.frame, r.d.trace, values.lit.color, r.o.leans, Motion.On()) end end
end

listen = function()
    if listening then return end
    listening = DW.OnSetting(function(scope, path)
        if type(path) ~= "string" then return end
        if on and path:lower():find("scale$") then Daylight.AfterCombat(rescale, "buttons.scale") end
        if scope ~= "PenUltimateUI" then return end
        local fight = InCombatLockdown()
        if fight and LIT[path] then return relight() end
        if not isSwitch(path) then return end
        if fight then lightDrawn() end
        if not on then return end
        if not wanted() then return stop() end
        for _, r in pairs(known) do if r.on and why(r) then guard(give, r) end end
        Motion.Crosses()
    end)
end

local function start()
    values = ns.Windows.Values()
    on = true
    if not followed then
        followed = true
        DB.Follow(hears)
        ns.me.On("StyleChanged", hears.scaled)
    end
    listen()
    for _, r in pairs(known) do soon(r, bring) end
    Motion.Crosses()
    if not searched then wake() end
end

local LAYERS = { "button", "buttonEdge", "buttonPrimary", "hover", "lit" }

local function reaches(layers)
    for _, l in ipairs(LAYERS) do if layers[l] then return true end end
    return false
end

-- Takes the buttons, gives them back, or draws them again after the windows setting at path changed (nil: any).
function WindowButtons.Apply(path)
    if not wanted() then
        if on then stop() end
        return
    end
    if not on then return start() end
    values = ns.Windows.Values()
    local layers = type(path) == "string" and Style.WindowReach(path:match("^windows%.(.+)$") or "") or nil

    -- Of the layers, a close X hangs on its window's border alone.

    if not layers or layers.border then Motion.Crosses() end
    if layers and not reaches(layers) then return end
    for _, r in pairs(known) do
        if not layers then soon(r, bring) elseif r.on then soon(r, draw) end
    end
end
