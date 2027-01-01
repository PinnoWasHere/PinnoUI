-- Which layer a piece of a frame draws in: one of the game's own levels, Background to Dialog, as a setting any part can take.
--
-- Low is the level of the game's own unit frames, and of ours. Windows and the map are Medium and cover it. A piece on Low draws
-- with its frame, at the level its own code gives it. A piece on another layer leaves its frame: pieces that share one keep the
-- order of Layers.ORDER, so none flickers over another.
--
-- A preview stands in the settings window, so its pieces keep the window's layer and only go behind or in front of their frame.

local _, ns = ...
if not ns.ready then return end

local Layers = {}
ns.Layers = Layers

Layers.LEVELS = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG" }
Layers.DEFAULT = "LOW"

local NAMES = { BACKGROUND = "Background", LOW = "Low", MEDIUM = "Medium", HIGH = "High", DIALOG = "Dialog" }
local RANK, CHOICES = {}, {}
for i, id in ipairs(Layers.LEVELS) do RANK[id], CHOICES[i] = i, { id, NAMES[id] } end
function Layers.Choices() return CHOICES end

-- What every Layer setting says under the pointer.
Layers.NOTE = "Low is the game's own level for unit frames, under the map and other windows. A higher one draws over more of the "
    .. "screen. In a fight, a change waits until it ends."

-- The pieces that can share a layer, the lowest first, and the frame levels each has to itself.
Layers.ORDER = { art = 1, portrait = 2, debuff = 3, buff = 4 }
local STEP = 12
-- The frame levels one layer stands for in a preview, which a preview's frame keeps free behind it.
local REACH = 60
Layers.ROOM = REACH

local stands = setmetatable({}, { __mode = "k" })    -- a piece that left its frame -> its layer

-- Puts piece, a frame of host's, on layer. own: its level while it draws with host. kind: its key of Layers.ORDER. sample: it is a
-- preview's. level(piece, n) sets its level, SetFrameLevel without one. Out of a fight for a piece the game protects.
function Layers.Set(piece, host, layer, own, kind, sample, level)
    local apart, n = layer ~= Layers.DEFAULT, own
    if apart and sample then
        local up, at = RANK[layer] - RANK[Layers.DEFAULT], host:GetFrameLevel()
        n = math.max(0, at + up * REACH + Layers.ORDER[kind] * STEP)
    elseif apart then
        n = Layers.ORDER[kind] * STEP
    end
    local want = apart and not sample and layer or nil
    if stands[piece] ~= want then

        -- A fixed one keeps its layer when its host moves to another parent (Passage.lua's veil).

        piece:SetFixedFrameStrata(false)
        piece:SetFrameStrata(want or host:GetFrameStrata())
        piece:SetFixedFrameStrata(want ~= nil)
        stands[piece] = want
    end
    (level or piece.SetFrameLevel)(piece, n)
end
