-- The words of a speech bubble (Bubble.lua) broken into lines that follow its shape: short, long, short. Nothing here draws or measures
-- anything: the caller gives the width of a piece of text.

local _, ns = ...
if not ns.ready then return end

local Words = {}
ns.BubbleWords = Words

local floor, max, min, sqrt, abs, log = math.floor, math.max, math.min, math.sqrt, math.abs, math.log

-- == Capitals ==

-- The capital of a letter of two bytes, by the code of the small one: Latin, Greek and Russian, or nil.
local function capital(code)
    if code >= 0xE0 and code <= 0xFE and code ~= 0xF7 or code >= 0x430 and code <= 0x44F or code >= 0x3B1 and code <= 0x3C9 and code ~= 0x3C2 then
        return code - 0x20
    end
    if code >= 0x450 and code <= 0x45F then return code - 0x50 end
    if code == 0xFF then return 0x178 end
    if code >= 0x139 and code <= 0x148 or code >= 0x179 and code <= 0x17E then return code % 2 == 0 and code - 1 or nil end
    if code >= 0x100 and code <= 0x177 and code ~= 0x131 and code ~= 0x138 and code ~= 0x149 then return code % 2 == 1 and code - 1 or nil end
end

local function raise(plain)
    return (plain:upper():gsub("[\195-\209][\128-\191]", function(two)
        local a, b = two:byte(1, 2)
        local code = capital((a - 192) * 64 + b - 128)
        return code and string.char(192 + floor(code / 64), 128 + code % 64) or nil
    end))
end

-- == Pieces ==

-- The game's own marks in a text, each kept whole: a link with its name, an icon, a texture, a hidden name and a color.
local MARKS = { "^|H.-|h.-|h", "^|T.-|t", "^|A.-|a", "^|K.-|k", "^|cn.-:", "^|c%x%x%x%x%x%x%x%x", "^|r", "^||" }

local function mark(text, at)
    for _, m in ipairs(MARKS) do
        local from, to = text:find(m, at)
        if from then return to end
    end
end

-- The words of text, split at its spaces, in capitals where caps. Each is { text, marked: it has one of the game's marks }.
local function split(text, caps)
    local out, word, marked, at = {}, "", false, 1
    local function done()
        if word ~= "" then out[#out + 1] = { word, marked } end
        word, marked = "", false
    end
    text = text:gsub("|n", " ")
    while at <= #text do
        local to = mark(text, at)
        if to then
            word, marked, at = word .. text:sub(at, to), true, to + 1
        elseif text:find("^%s", at) then
            done()
            at = at + 1
        else
            to = (text:find("[%s|]", at + 1) or #text + 1) - 1
            local plain = text:sub(at, to)
            word, at = word .. (caps and raise(plain) or plain), to + 1
        end
    end
    done()
    return out
end

-- The pieces a line may end after: each { text, width, gap: a space stands before it }. A word wider than wide, as a line of Chinese is,
-- is cut between its letters.
local function pieces(text, caps, wide, width)
    local out = {}
    for _, w in ipairs(split(text, caps)) do
        local long = width(w[1])
        if long <= wide or w[2] then
            out[#out + 1] = { w[1], long, true }
        else
            local letters = {}
            for c in w[1]:gmatch("[%z\1-\127\192-\255][\128-\191]*") do letters[#letters + 1] = c end
            local each = max(1, floor(#letters * wide / long / 5))
            for i = 1, #letters, each do
                local part = table.concat(letters, "", i, min(#letters, i + each - 1))
                out[#out + 1] = { part, width(part), i == 1 }
            end
        end
    end
    return out
end

-- == Lines ==

-- How long line i of n is in a round shape, to its middle one.
local function share(i, n) return sqrt(1 - 0.62 * ((i - 0.5) / n * 2 - 1) ^ 2) end

-- Where the lines of list end when there are n of them, as near as can be to the shape's own widths, or nil. ends: the width up to each piece.
local function breaks(list, ends, space, n)
    local total, count = 0, #list
    for i = 1, n do total = total + share(i, n) end
    local cost, from = { [0] = 0 }, {}
    for line = 1, n do
        local goal, now = ends[count] * share(line, n) / total, {}
        from[line] = {}
        for to = line, count - (n - line) do
            for before = line - 1, to - 1 do
                local was = cost[before]
                if was and (before > 0) == (line > 1) then
                    local wide = ends[to] - ends[before] - (list[before + 1][3] and space or 0)
                    local v = was + (wide - goal) ^ 2
                    if not now[to] or v < now[to] then now[to], from[line][to] = v, before end
                end
            end
        end
        cost = now
    end
    if not cost[count] then return nil end
    local out, at = {}, count
    for line = n, 1, -1 do
        out[line] = at
        at = from[line][at]
    end
    return out
end

-- Text in lines high px high, for a shape ratio times as wide as high: { text, widths: each line's }. width(s): the px s takes. caps: all in
-- capitals. most: no line is cut from words wider than this.
function Words.Lay(text, high, ratio, most, caps, width)
    local list = pieces(text, caps, most, width)
    if #list == 0 then return { text = text, widths = { 0 } } end
    local space, ends, at = width("a a") - width("aa"), { [0] = 0 }, 0
    for i, p in ipairs(list) do
        at = at + p[2] + (p[3] and space or 0)
        ends[i] = at
    end
    local best, off
    local guess = sqrt(at / high / ratio)
    for n = max(1, min(#list, floor(guess))), max(1, min(#list, floor(guess) + 2)) do
        local cuts = breaks(list, ends, space, n)
        local lines, widths, wide, from = {}, {}, 0, 1
        for i, to in ipairs(cuts) do
            local line = {}
            for k = from, to do line[#line + 1] = (k > from and list[k][3] and " " or "") .. list[k][1] end
            lines[i], widths[i] = table.concat(line), ends[to] - ends[from - 1] - (list[from][3] and space or 0)
            wide, from = max(wide, widths[i]), to + 1
        end
        local how = abs(log(max(wide, 1) / (n * high) / ratio))
        if not off or how < off then best, off = { text = table.concat(lines, "\n"), widths = widths }, how end
    end
    return best
end
