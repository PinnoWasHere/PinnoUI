-- The Chat page's Speech bubbles section: which of the five looks they have, then the colors of the words, made from Style.BUBBLE.text (D42).
-- Daylight UI's own rows follow. Its preview is one bubble of each kind of talk, drawn by the live code (Windows/Bubble.lua). Opening
-- it writes nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Daylight, Style, Geometry = ns.Workspace, ns.Controls, ns.Daylight, ns.Style, ns.Geometry
local S = Style.BUBBLE

local WB = {}
ns.WorkspaceBubbles = WB

-- Bubble.lua loads after the settings.
local function get(key) return ns.Bubble.Get(key) end

local function changed() Workspace.Refresh() end

-- Why no bubble has this look now, or nil.
local function why()
    if ns.Shells.State() ~= "on" then return "The bubbles are drawn with the windows. Turn on Windows on the Windows page." end
    if Daylight.Chat.Setting("bubbles") ~= true then return "Daylight UI's Chat bubbles are off." end
end

local function own(key)
    local path, default = "bubbles." .. key, ns.DEFAULTS.bubbles[key]
    local function set(v)
        Daylight.SetOwn(path, v)
        changed()
    end
    local function isDefault()
        local v = get(key)
        if type(v) ~= "table" then return v == default end
        return v[1] == default[1] and v[2] == default[2] and v[3] == default[3]
    end
    return set, { isDefault = isDefault, run = function() set(type(default) == "table" and { unpack(default) } or default) end },
        Workspace.OwnKeep(path, changed)
end

-- When a row does nothing, by the looks (names between spaces) that have what it sets: whether, and why.
local function only(looks)
    local function reason()
        return why() or not (" " .. looks .. " "):find(" " .. get("look") .. " ", 1, true) and "The look you picked has no such part." or nil
    end
    return function() return reason() ~= nil end, reason
end

local EVERY = {}
for i, l in ipairs(S.looks) do EVERY[i] = l[1] end
EVERY = table.concat(EVERY, " ")

local function look(parent)
    local set, reset = own("look")
    local disabled, reason = only(EVERY)
    return Controls.Dropdown(parent, { label = "Bubble look", choices = function() return S.looks end, disabled = disabled, reason = reason,
        desc = "A shape for each kind has a balloon for say, a burst for yells, a blue edge for party and raid, torn parchment for creatures and a "
            .. "caption box for emotes. The name tag has the speaker's class color. In dungeons, raids and battlegrounds the game keeps its own bubbles.",
        get = function() return get("look") end, set = set, reset = reset })
end

local function capitals(parent)
    local set, reset = own("capitals")
    local disabled, reason = only(EVERY)
    return Controls.Check(parent, { label = "All capitals", disabled = disabled, reason = reason, reset = reset,
        desc = "Everything people say is lettered in capitals. Off, only yells are.",
        get = function() return get("capitals") end, set = set })
end

-- The color of one kind of words.
local function words(l)
    local key, label, looks = l[1] .. "Color", l[2], l[4]
    return function(parent)
        local set, reset, keep = own(key)
        local disabled, reason = only(looks)
        return Controls.Swatch(parent, { label = label, disabled = disabled, reason = reason, keep = keep, reset = reset,
            get = function()
                local c = get(key)
                return { c[1], c[2], c[3] }
            end,
            set = function(v) set({ v[1], v[2], v[3] }) end })
    end
end

local list = { "Look", { look, capitals }, "Words" }

-- Two to a line.
for i = 1, #S.text, 2 do list[#list + 1] = { words(S.text[i]), S.text[i + 1] and words(S.text[i + 1]) } end

WB.Rows = Workspace.Binder({ store = function() return {} end, missing = function() return false end, changed = changed, set = function() end,
    defaults = {} }).rows(list)

-- == The preview ==

WB.SAMPLES = {
    { { text = "lol", kind = "say", name = "Secky", class = "MAGE" }, { text = "Ogre at the gate!", kind = "yell", name = "Walfrey", class = "WARRIOR" },
        { text = "Pull after this one", kind = "party", name = "Ladd", class = "PALADIN" } },
    { { text = "Fresh bread! Still warm.", kind = "npc", name = "Innkeeper" }, { text = "psst, over here", kind = "whisper", name = "Stranger" },
        { text = "Secky waves at everyone.", kind = "emote", name = "Secky", class = "MAGE" } },
}
local GAP = 24                                      -- px between two bubbles

local stage, views

-- What the preview is drawn with, or nil before its first draw: rows of { host, ours }.
function WB.Views() return views end

local function newView()
    local host = CreateFrame("Frame", nil, stage.frame)
    host:SetSize(1, 1)
    return { host = host, ours = ns.Bubble.New(host) }
end

local function lay()
    views = views or {}
    local px = Geometry.Snap((Daylight.Chat.Setting("bubbleSize") or 12) / (Geometry.Px(UIParent, 1) * UIParent:GetEffectiveScale()))
    local wide, high = 1, 0
    for i, row in ipairs(WB.SAMPLES) do
        views[i] = views[i] or {}
        local x, up, at = 0, 0, {}
        for j, who in ipairs(row) do
            local v = views[i][j] or newView()
            views[i][j] = v
            local l, r, u = ns.Bubble.Draw(v.ours, who.text, who, px, v.host, 0)
            at[j], x, up = x + l, x + l + r + GAP, math.max(up, u)
        end
        high = high + up + GAP
        for j, v in ipairs(views[i]) do
            v.host:ClearAllPoints()
            v.host:SetPoint("BOTTOM", stage.frame, "TOPLEFT", Geometry.Px(v.host, at[j]), -Geometry.Px(v.host, high - GAP))
        end
        wide = math.max(wide, x - GAP)
    end
    return math.ceil(wide), math.ceil(high)
end

function WB.Draw(frame)
    stage = stage or ns.WorkspacePreview.NewStage()
    stage.Draw(frame, lay)
end
