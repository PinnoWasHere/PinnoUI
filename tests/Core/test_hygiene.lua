local stub = require("stub")
local H = require("pu_harness")

-- Daylight UI's hygiene checks (its tests/Core/test_hygiene.lua, loaded from the
-- checkout), run on PenUltimate UI's shipped files: no temporary code, no accidental
-- globals, US spelling, and the look rules (no hand-built close X, text box, scroll
-- bar or font file, no game control template or menu, no neutral gray text, no
-- typed-in text colors, no fixed Daylight colors). Every allow list starts empty, so
-- an exception needs a reviewed reason here. Its checks of Daylight UI's own layout,
-- locale and docs are left out; the ones below take their place for the plugin.

local ALLOW_LISTS = { "CLOSE_ART_OK", "EDITBOX_OK", "SCROLL_OK", "FONT_FILE_OK", "GLOBALS_OK", "GRAY_OK",
                      "TEXT_COLOR_OK", "DAYLIGHT_OK", "DAYLIGHT_PENDING" }

local L = H.daylightChecks("test_hygiene", {
    skip = {
        "hygiene: the shipped list is found (the check above isn't empty)",
        "hygiene: the tests load every shipped file, in the .toc's order",
        "hygiene: our own text goes through L (core, Character, and modules done)",
        "hygiene: no British spelling in shipped comments or the docs",
    },
    rename = {
        ["hygiene: no temporary or debug code in a shipped file (use DaylightUI_Dev/)"] =
            "hygiene: no temporary or debug code in a shipped file",
    },
    fit = function(L)
        -- Shipped means what the plugin's .toc lists.
        L.set("shippedTocs", function() return { stub.PLUGIN_TOC } end)
        for _, name in ipairs(ALLOW_LISTS) do H.empty(L.get(name)) end
        -- PenUltimate UI's one place for font files (its own fonts, registered for SharedMedia).
        L.get("FONT_FILE_OK")[stub.PLUGIN_DIR .. "Look/Media.lua"] = true
        -- PenUltimate UI has its own look (Study 009), so its control kit is the one place that
        -- builds a text box (the embedded numeric field of the approved slider and stepper),
        -- and the workspace's scroll area scrolls by wheel: no 009 scroll bar is approved yet.
        L.get("EDITBOX_OK")[stub.PLUGIN_DIR .. "Settings/Controls.lua"] = true
        L.get("SCROLL_OK")[stub.PLUGIN_DIR .. "Settings/Workspace.lua"] =
            "009 workspace scrolls by wheel; no approved 009 scroll bar yet"
        -- The plugin's own globals.
        L.set("ourName", function(name)
            return name:find("^PenUltimateUI") or name:find("^SLASH_PENULTIMATEUI")
                or name:find("^BINDING_[%u_]*PENULTIMATEUI")
        end)
    end,
})

local shippedFiles, read, MARKERS, britishIn = L.get("shippedFiles"), L.get("read"), L.get("MARKERS"), L.get("britishIn")

T.test("hygiene: the shipped list is found (the checks above aren't empty)", function()
    local files, set = shippedFiles(), {}
    for i = 1, #files do
        set[files[i]] = true
        T.truthy(read(files[i]), "a listed file is on disk: " .. files[i])
    end
    T.truthy(#files > 0, "found " .. #files .. " shipped files")
    local dir = stub.PLUGIN_DIR
    T.truthy(set[dir .. "PenUltimateUI.lua"], "PenUltimateUI.lua is in the shipped list")
end)

T.test("hygiene: the allow lists hold only what PenUltimate UI needs, and the own-name rule is the plugin's", function()
    local dir = stub.PLUGIN_DIR
    for _, name in ipairs(ALLOW_LISTS) do
        local list = L.get(name)
        local only = { FONT_FILE_OK = "Look/Media.lua", EDITBOX_OK = "Settings/Controls.lua", SCROLL_OK = "Settings/Workspace.lua" }
        if only[name] then
            local keys = {}
            for k in pairs(list) do keys[#keys + 1] = k end
            T.eq(table.concat(keys, ","), dir .. only[name], name .. " holds only " .. only[name])
        else
            T.eq(next(list), nil, name .. " is empty")
        end
    end
    local ourName = L.get("ourName")
    T.truthy(ourName("PenUltimateUIDB"), "PenUltimateUIDB")
    T.truthy(ourName("SLASH_PENULTIMATEUI1"), "SLASH_PENULTIMATEUI1")
    T.falsy(ourName("DaylightUIDB"), "Daylight UI's own global")
end)

T.test("hygiene: the marker check finds a marker", function()
    local function marked(line)
        for _, m in ipairs(MARKERS) do if line:find(m) then return true end end
        return false
    end
    T.truthy(marked("local a = 1 -- TEMP"), "-- TEMP")
    T.truthy(marked("-- TEMPORARY probe"), "TEMPORARY")
    T.falsy(marked("local TEMPO = 2"), "a word that starts the same")
    T.falsy(marked("-- template"), "template")
end)

-- A shipped file the tests never load is never tested, and another order can hide
-- a load-order bug. Load the plugin as the tests do and compare what loaded with its
-- .toc. The fake game loads no Libs/ and no XML.
T.test("hygiene: the plugin's tests load each shipped file of their game in .toc order", function()
    local seen, original = {}, loadfile
    rawset(_G, "loadfile", function(file, ...)
        if type(file) == "string" and H.IsPluginFile(file) then seen[#seen + 1] = file end
        return original(file, ...)
    end)
    stub.ForgetCompiled()
    local fine, problem = pcall(stub.LoadPlugin, { asShipped = true })
    rawset(_G, "loadfile", original)
    stub.ForgetCompiled()
    assert(fine, problem)
    local dir = stub.PLUGIN_DIR
    local _, files = stub.ReadToc(stub.PLUGIN_TOC, os.getenv("PENULTIMATEUI_GAME") or "forever")
    local want = {}
    for _, f in ipairs(files) do
        if not f:find("^Libs/") then want[#want + 1] = dir .. f end
    end
    T.truthy(#want > 0, stub.PLUGIN_TOC .. " lists files")
    T.eq(table.concat(seen, "\n"), table.concat(want, "\n"), "the files the tests load, in the .toc's order (see stub.LoadPlugin)")
end)

T.test("hygiene: a file the .toc marks for one game is listed for that game alone", function()
    local path = os.tmpname()
    local fh = assert(io.open(path, "wb"))
    fh:write("## Version: 1\nA.lua\nSub\\B.lua [AllowLoadGameType standard]\r\nC.lua [AllowLoadGameType camelot]\n")
    fh:close()
    local function names(game) return table.concat((select(2, stub.ReadToc(path, game))), " ") end
    local all, forever, retail = names(), names("forever"), names("retail")
    fh = assert(io.open(path, "wb"))
    fh:write("A.lua [AllowLoadGameType standrad]\n")
    fh:close()
    local fine = pcall(stub.ReadToc, path)
    os.remove(path)
    T.eq(all, "A.lua Sub/B.lua C.lua")
    T.eq(forever, "A.lua C.lua")
    T.eq(retail, "A.lua Sub/B.lua")
    T.falsy(fine, "a mark no game knows is an error")
end)

-- The client runs Lua 5.1 and the tests run LuaJIT, which also takes goto, labels and the
-- \x, \z and \u escapes. A file that uses one loads here and not in the game.
local function notLua51(path)
    local fh = io.open(path, "rb")
    if not fh then return { "cannot read " .. path } end
    local found, n = {}, 0
    for line in fh:lines() do
        n = n + 1
        local code = line:gsub("%-%-.*$", "")
        local bare = code:gsub('"[^"]*"', '""'):gsub("'[^']*'", "''")
        if bare:find("%f[%w_]goto%s+[%a_]") or bare:find("::[%a_][%w_]*::") then
            found[#found + 1] = path .. ":" .. n .. " goto or a label"
        end
        if code:find("\\x%x%x") or code:find("\\z") or code:find("\\u{") then
            found[#found + 1] = path .. ":" .. n .. " an escape Lua 5.1 does not read"
        end
    end
    fh:close()
    return found
end

T.test("hygiene: every shipped Lua file is Lua 5.1, the client's language", function()
    local _, files = stub.ReadToc(stub.PLUGIN_TOC)
    local found, checked = {}, 0
    for _, f in ipairs(files) do
        if f:find("%.lua$") then
            checked = checked + 1
            for _, problem in ipairs(notLua51(stub.PLUGIN_DIR .. f:gsub("\\", "/"))) do found[#found + 1] = problem end
        end
    end
    T.truthy(checked > 0, "the .toc lists Lua files")
    T.eq(table.concat(found, "\n"), "", "LuaJIT-only syntax in a shipped file")
    local sample = os.tmpname()
    local fh = assert(io.open(sample, "wb"))
    fh:write('for i = 1, 2 do\n    if i == 1 then goto continue end\n    ::continue::\nend\nlocal s = "\\x41"\n-- goto in a comment\n')
    fh:close()
    local hits = notLua51(sample)
    os.remove(sample)
    T.eq(#hits, 3, "the check finds a goto, a label and an escape, and not a comment")
end)

-- A lower-case name read from the globals is Lua's, the client's, or a local used outside its block, which is nil in the game.
local PLAIN = {}
for name in ([[assert coroutine date debugprofilestop error geterrorhandler getmetatable hooksecurefunc ipairs issecretvalue issecurevariable
    math next pairs pcall rawequal rawget rawset select setmetatable string tContains table time tonumber tostring type unpack wipe
    xpcall]]):gmatch("%S+") do PLAIN[name] = true end

local function unknownNames(chunk, name)
    local found, seen = {}, {}
    require("jit.bc").dump(chunk, { write = function(_, ...)
        for word in table.concat({ ... }):gmatch('GGET[^;\n]*; "(%l[%w_]*)"') do
            if not PLAIN[word] and not seen[word] then
                seen[word] = true
                found[#found + 1] = name .. " reads " .. word
            end
        end
    end, flush = function() end, close = function() end }, true)
    return found
end

T.test("hygiene: no shipped file reads a name nothing defines", function()
    local _, files = stub.ReadToc(stub.PLUGIN_TOC)
    local found, checked = {}, 0
    for _, f in ipairs(files) do
        if f:find("%.lua$") then
            checked = checked + 1
            local text = assert(read(stub.PLUGIN_DIR .. f:gsub("\\", "/")))
            for _, one in ipairs(unknownNames(assert(loadstring(text)), f)) do found[#found + 1] = one end
        end
    end
    T.truthy(checked > 0, "the .toc lists Lua files")
    T.eq(table.concat(found, "\n"), "", "a local used outside its block, or a misspelled name")
    local sample = assert(loadstring("do local function lost() end lost() end\nreturn function() lost() end"))
    T.eq(#unknownNames(sample, "sample"), 1, "the check finds one in a nested function")
end)

-- US spelling in comments and in this repo's own docs (text in `backticks` and in
-- fenced code is code, so it's skipped).
local DOCS = { "README.md", "CONTRIBUTING.md", "CHANGELOG.md", "AGENTS.md" }

T.test("hygiene: no British spelling in shipped comments or this repo's docs", function()
    local bad = {}
    local function eachLine(path)
        return ((read(path) or "") .. "\n"):gmatch("(.-)\n")
    end
    local files = shippedFiles()
    for i = 1, #files do
        local n = 0
        for line in eachLine(files[i]) do
            n = n + 1
            local comment = line:match("%-%-(.*)$")
            local word = comment and britishIn(comment)
            if word then bad[#bad + 1] = ("%s:%d: %s"):format(files[i], n, word) end
        end
    end
    for _, name in ipairs(DOCS) do
        local path, n, inCode = H.ROOT .. name, 0, false
        for line in eachLine(path) do
            n = n + 1
            if line:find("^%s*```") then
                inCode = not inCode
            elseif not inCode then
                local word = britishIn(line)
                if word then bad[#bad + 1] = ("%s:%d: %s"):format(path, n, word) end
            end
        end
    end
    T.eq(table.concat(bad, "\n"), "", "US spelling, please (color, gray)")
end)

-- The packager uploads CHANGELOG.md whole as each release's notes, so it holds one
-- version: the one the toc names.
T.test("hygiene: the changelog holds only the toc's version", function()
    local text = read(H.ROOT .. "CHANGELOG.md") or ""
    local heads = {}
    for v in text:gmatch("%f[^\n%z]# PenUltimate UI ([^\n]+)") do heads[#heads + 1] = v end
    local toc = (read(H.ROOT .. "PenUltimateUI.toc") or ""):match("## Version: ([^\r\n]+)")
    T.eq(#heads, 1, "one version heading: " .. table.concat(heads, ", "))
    T.eq(heads[1], toc, "the toc's version")
end)

-- The client shows a question mark where the .toc names no icon.
T.test("hygiene: the AddOns list has the addon's icon and a description", function()
    local toc = read(H.ROOT .. "PenUltimateUI.toc") or ""
    local file = (toc:match("## IconTexture: Interface\\AddOns\\PenUltimateUI\\([^\r\n]+)") or "none"):gsub("\\", "/")
    local head = (read(H.ROOT .. file) or ""):sub(1, 18)
    T.eq(#head, 18, "the icon's file: " .. file)
    local wide, high = head:byte(13) + head:byte(14) * 256, head:byte(15) + head:byte(16) * 256
    T.eq(wide .. " x " .. high, "64 x 64", "a square the client can load")
    T.truthy(toc:match("## Notes: %S"), "the description")
end)

-- What may still hold an earlier name: what players' settings were saved under, the old slash commands, the author and a character.
local OLD_NAMES = { "PinnoWasHere", "Pinline%d+%a*", "pinline%u%a+", "pinnoName", "pinnoWindow", '"Pinno"', "Pinno the Druid",
    '"/pinno"', '"/pinnoui"', '"/pinline"' }
local OLD_HOLDERS = { ["Renamed.lua"] = true }

T.test("hygiene: no shipped file holds the addon's earlier names outside what was saved under them", function()
    local found = {}
    for _, path in ipairs(shippedFiles()) do
        local name, n = path:sub(#stub.PLUGIN_DIR + 1), 0
        for line in (read(path) .. "\n"):gmatch("(.-)\n") do
            n = n + 1
            local listed = name == "Look/Media.lua" and line:find('%["Pin')
            for _, allowed in ipairs(OLD_NAMES) do line = line:gsub(allowed, "") end
            local low = line:lower()
            if not (OLD_HOLDERS[name] or listed) and (low:find("pin[n]o") or low:find("pinline")) then
                found[#found + 1] = name .. ":" .. n
            end
        end
    end
    T.eq(table.concat(found, "\n"), "")
end)

T.test("hygiene: the store page's number and Daylight UI as a requirement go with the zip", function()
    T.truthy(read(stub.PLUGIN_TOC):find("## X-Curse-Project-ID: 1929578", 1, true))
    T.truthy(read(stub.PLUGIN_DIR .. ".pkgmeta"):find("required%-dependencies:%s+%- daylightui"))
end)
