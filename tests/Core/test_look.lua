local stub = require("stub")
local H = require("pu_harness")
local ALLOW = require("look_allow")

-- One look: only Render.lua draws and sets text color, only Style.lua holds colors and names a
-- typeface, only Media.lua holds file paths. Recipes are data and may name colors and sizes.
-- docs/reference/components.md lists the builders; this test keeps every other file off them.
-- A reviewed exception goes in tests/helpers/look_allow.lua, keyed by ban and line.

local OWNERS = {
    ["Look/Render.lua"] = true, ["Look/Style.lua"] = true, ["Look/Media.lua"] = true,
    ["Settings/Former.lua"] = true,          -- former defaults, compared with saved values and never drawn
}
local DATA = { "^Recipes/", "^Preset%.lua$" }

-- == Color literals ==

local NUMBER = "^%d*%.?%d+$"

local function unit(s)
    local v = s:find(NUMBER) and tonumber(s)
    return v ~= nil and v >= 0 and v <= 1
end

-- The comma-separated items of a call's or table's inside, with nested brackets and strings
-- reduced to one placeholder each.
local function items(inside)
    inside = inside:gsub('"[^"]*"', "s"):gsub("'[^']*'", "s"):gsub("%b()", "x"):gsub("%b{}", "x")
    local out = {}
    for part in (inside .. ","):gmatch("([^,]*),") do out[#out + 1] = part:match("^%s*(.-)%s*$") end
    if out[#out] == "" then out[#out] = nil end
    return out
end

-- A call whose last three or four arguments are numbers in 0..1, such as
-- t:SetVertexColor(1, 0.8, 0.5) or Render.TextColor(fs, 1, 1, 1).
local function colorCall(line)
    local function scan(s)
        for group in s:gmatch("%b()") do
            local args, run = items(group:sub(2, -2)), 0
            for i = #args, 1, -1 do
                if unit(args[i]) then run = run + 1 else break end
            end
            if run == 3 or run == 4 then return true end
            if scan(group:sub(2, -2)) then return true end
        end
        return false
    end
    return scan(line)
end

-- A table of three or four numbers in 0..1, such as { 0.25, 1, 0.25 }, named or not.
local function colorTable(line)
    local function scan(s)
        for group in s:gmatch("%b{}") do
            local list, all = items(group:sub(2, -2)), true
            for _, v in ipairs(list) do
                if not unit(v) then all = false end
            end
            if all and (#list == 3 or #list == 4) then return true end
            if scan(group:sub(2, -2)) then return true end
        end
        return false
    end
    return scan(line)
end

-- == The bans ==

local BANNED = {
    { "CreateTexture%s*%(", "draws a texture (use Render)" },
    { "CreateLine%s*%(", "draws a line (use Render)" },
    { "CreateMaskTexture%s*%(", "makes a mask (use Render)" },
    { "SetColorTexture%s*%(", "sets a color (use Style and Render)" },
    { "SetVertexColor%s*%(", "sets a color (use Style and Render)" },
    { "SetGradient%s*%(", "sets a gradient (use Render)" },
    { "SetFont%s*%(", "sets a font (use Style)" },
    { "Interface\\\\", "names a file path (use Media)" },
    { "TextColor%s*%([^\n]-ClassColor%s*%(","colors text with a bar's class color (use Style.ClassTextColor)" },
    { "TextColor%s*%([^,\n]+,%s*Style%.Accent%s*%(", "colors text with the bare accent (use Style.AccentWords)" },
    { "[\"']Pinline%d", "names a Comic Page face (use a role in Style.TYPE)" },
    { "Render%.Single%s*%(", "draws a line of copies round a text (use Burst.Letters)", id = "textLine" },
    { "CreateFontString%s*%(", "makes a font string (use Render)", id = "fontString" },
    { "SetTextColor%s*%(", "colors text (use Render.TextColor)", id = "textColor" },
    { "[Ii]nterface/", "names a file path (use Media)", id = "slashPath" },
    { colorCall, "types a color into a call (use Style)", id = "colorCall" },
    { colorTable, "types a color table (use Style)", id = "colorTable" },
    { "|c[fF][fF]", "types a |cff text color (use Style)", id = "colorCode" },
    { "Style%.Hex%s*%(", "makes a color from typed hex (keep it in Style)", id = "styleHex" },
    { "[\"']#?%x%x%x%x%x%x[\"']", "types a hex color (use Style)", id = "hexString" },
}

-- A seeded hit and a seeded miss for each ban.
local SAMPLES = {
    ["CreateTexture%s*%("] = { 'f:CreateTexture(nil, "ARTWORK")', "Render.Tex(v, key)" },
    ["CreateLine%s*%("] = { "f:CreateLine()", "Render.Execute(v, list)" },
    ["CreateMaskTexture%s*%("] = { "f:CreateMaskTexture()", "Render.Tex(v, key)" },
    ["SetColorTexture%s*%("] = { "t:SetColorTexture(1, 0, 0)", "Render.Tex(v, key)" },
    ["SetVertexColor%s*%("] = { "t:SetVertexColor(1, 1, 1)", "Render.BarColors(bar, c)" },
    ["SetGradient%s*%("] = { 't:SetGradient("HORIZONTAL", a, b)', "Render.BarColors(bar, c)" },
    ["SetFont%s*%("] = { 'fs:SetFont(path, 12, "")', "Render.Font(fs, key, 12)" },
    ["TextColor%s*%([^\n]-ClassColor%s*%("] = { "Render.TextColor(fs, Style.ClassColor(token))",
        "Render.TextColor(fs, Style.ClassTextColor(token))" },
    ["TextColor%s*%([^,\n]+,%s*Style%.Accent%s*%("] = { "Render.TextColor(fs, Style.Accent())", "Render.TextColor(fs, Style.AccentWords())" },
    ["[\"']Pinline%d"] = { 'local font = "Pinline600"', 'local name = "Pinno"' },
    ["Interface\\\\"] = { 'local p = "Interface\\\\AddOns\\\\X"', "local p = Media.WHITE" },
    textLine = { "Render.Single(copy)", "Burst.Letters(fs, size, share, set)" },
    fontString = { 'local fs = f:CreateFontString(nil, "OVERLAY")', "local fs = Render.Text(f)" },
    textColor = { "b.text:SetTextColor(c[1], c[2], c[3])", "Render.TextColor(b.text, c)" },
    slashPath = { 'local p = "Interface/AddOns/X"', 'local name = "Interface"' },
    colorCall = { "Render.TextColor(fs, 1, 0.82, 0)", "Geometry.At(t, f, 0, 0, 12, 4)" },
    colorTable = { 'local DIM = { 0.6, 0.6, 0.6 }', "local GAP = { 2, 4, 6 }" },
    colorCode = { 'local s = "|cffd5b47cPinno|r"', 'local s = "|T" .. icon .. "|t"' },
    styleHex = { 'local c = Style.Hex("#d5b47c")', 'local c = Style.Color("accent")' },
    hexString = { 'color = "d5b47c",', 'local key = "d5b47"' },
}

local function files()
    local dir = stub.PLUGIN_DIR
    local _, list = stub.ReadToc(stub.PLUGIN_TOC)
    local out = {}
    for _, f in ipairs(list) do out[#out + 1] = { rel = f:gsub("\\", "/"), path = dir .. f:gsub("\\", "/") } end
    return out
end

local function isFree(rel)
    if OWNERS[rel] then return true end
    for _, pat in ipairs(DATA) do
        if rel:find(pat) then return true end
    end
    return false
end

-- Code only: comments removed, their lines kept so line numbers hold. Strings stay, because
-- a path, a color code or a face key is a string.
local function code(text)
    text = text:gsub("(%-%-%[(=*)%[.-%]%2%])", function(c) return (c:gsub("[^\n]", "")) end)
    text = text:gsub("%-%-[^\n]*", "")
    return text
end

local function hits(rule, line)
    if type(rule[1]) == "function" then return rule[1](line) end
    return line:find(rule[1]) ~= nil
end

T.test("look: only Render, Style and Media draw, color and name files", function()
    local bad, used = {}, {}
    for _, f in ipairs(files()) do
        if not isFree(f.rel) then
            local text = H.read(f.path)
            T.truthy(text, "read " .. f.path)
            local n = 0
            for line in (code(text) .. "\n"):gmatch("([^\n]*)\n") do
                n = n + 1
                local trimmed = line:match("^%s*(.-)%s*$")
                for _, rule in ipairs(BANNED) do
                    if hits(rule, line) then
                        local key = f.rel .. "|" .. trimmed
                        if rule.id and ALLOW[rule.id] and ALLOW[rule.id][key] then
                            used[rule.id .. "|" .. key] = (used[rule.id .. "|" .. key] or 0) + 1
                        else
                            bad[#bad + 1] = ("%s:%d %s"):format(f.rel, n, rule[2])
                        end
                    end
                end
            end
        end
    end
    T.eq(table.concat(bad, "\n"), "", "drawing outside the look's own files")
    local stale = {}
    for id, list in pairs(ALLOW) do
        for key, entry in pairs(list) do
            local want = type(entry) == "table" and entry.n or 1
            local got = used[id .. "|" .. key] or 0
            if got ~= want then stale[#stale + 1] = ("%s %s: matched %d, allowed %d"):format(id, key, got, want) end
        end
    end
    table.sort(stale)
    T.eq(table.concat(stale, "\n"), "", "a look_allow.lua entry that no longer matches its count")
end)

T.test("look: every allow entry is for a known ban and gives a reason", function()
    local ids = {}
    for _, rule in ipairs(BANNED) do
        if rule.id then ids[rule.id] = true end
    end
    for id, list in pairs(ALLOW) do
        T.truthy(ids[id], "look_allow.lua names a ban the test has: " .. id)
        for key, entry in pairs(list) do
            local why = type(entry) == "table" and entry[1] or entry
            T.truthy(type(why) == "string" and #why > 10, "a reason for " .. id .. " " .. key)
            T.truthy(key:find("^[^|]+%.lua|"), "keyed file|line: " .. key)
        end
    end
end)

T.test("look: the check catches each banned call, and passes its near miss", function()
    for _, rule in ipairs(BANNED) do
        local name = rule.id or rule[1]
        local sample = SAMPLES[name]
        T.truthy(sample, "samples for " .. name)
        T.truthy(hits(rule, code(sample[1])), name .. " finds: " .. sample[1])
        T.falsy(hits(rule, code(sample[2])), name .. " passes: " .. sample[2])
    end
    T.falsy(code("-- t:SetVertexColor(1, 1, 1)"):find("SetVertexColor%s*%("), "a comment is not code")
    T.eq(select(2, code("a\n--[[ x\ny ]]\nb"):gsub("\n", "")), 3, "a block comment keeps its lines")
    T.truthy(colorCall("f(Style.X(a), 1, 1, 1)"), "a color after a nested call")
    T.falsy(colorCall('f("1, 1, 1")'), "numbers inside a string are not arguments")
    T.falsy(colorTable("{ 1, 1, 1, 1, 1 }"), "five numbers are not a color")
end)

T.test("look: the owners and data files are the ones the toc ships", function()
    local set = {}
    for _, f in ipairs(files()) do set[f.rel] = true end
    for name in pairs(OWNERS) do T.truthy(set[name], name .. " is in the toc") end
end)
