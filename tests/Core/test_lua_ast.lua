local A = require("lua_ast")
local check = require("lua_check")
local S = require("secret_scan")
local secretUses = require("secret_uses")

-- The scanner's parser checked against LuaJIT (docs/tasks/secret-scanner-model.yaml): every
-- product file loads, and lua_ast's tokens and parse of it compile to LuaJIT's own bytecode.

T.test("lua_ast: every product file's tokens and parse compile to LuaJIT's own bytecode", function()
    local files, bad = S.productFiles(), {}
    T.truthy(#files > 30, "the TOC's files")
    for _, f in ipairs(files) do
        local err = check(S.file(f).src)
        if err then bad[#bad + 1] = f .. ": " .. err end
    end
    T.eq(table.concat(bad, "\n"), "", "files the parser misreads")
end)

T.test("lua_ast: LuaJIT's forms the parser once misread", function()
    local CASES = {
        "local goto = 1\nlocal t = { goto = goto }\nt.goto = goto\ngoto = 2\ngoto l\n::l::\nreturn goto",
        "return 0x1.8p1, 0xA.8, 0x1p-2, 0X1P+2, 1e-3, 1E+2, .5, 3., 0x10, 1e2 - 1",
        "local s = \"a\\z\n   b\" .. 'c\\\r\nd' .. \"e\\\n\rf\" .. 'g\\\nh' return s",
        "local v = 1 -- hi\rreturn v + 1",
        "local v = 1 --[[ a\r b ]] v = 2\rreturn v",
        "local s = [[a\r\nb]] .. [==[c]]d]==] return s",
        "local f = function() return false end\nlocal v = 1\nlocal a = f{} or v\nreturn a",
        "local f = function() return false end\nlocal a = f'x' or f{ 1 } and f\"y\"\nreturn a",
        "local t = {}\nt[\"[\"] = 1\nt[ [=[v]=] ] = 2\nreturn t[(\"v\")]",
        "local function f(...) return select(\"#\", ...) end\nreturn f(1, nil)",
        "local t = { 1, 2; x = 3, [4] = 5, }\nfor i = #t, 1, -1 do t[i] = - -t[i] end\nreturn t",
    }
    local bad = {}
    for _, src in ipairs(CASES) do
        local err = check(src)
        if err then bad[#bad + 1] = src:gsub("[\r\n]", " | ") .. " -> " .. err end
    end
    T.eq(table.concat(bad, "\n"), "", "forms the parser misreads")

    -- The comment ends at the carriage return, so the return is a statement.

    local chunk = assert(A.parse("local v = 1 -- hi\rreturn v + 1"))
    T.eq(#chunk.body, 2, "two statements")
    T.eq(chunk.body[2].k, "Return")

    -- A table argument ends the call; or joins the call's result.

    chunk = assert(A.parse("local a = f{} or v"))
    T.eq(chunk.body[1].exprs[1].k, "Binop")
    T.eq(chunk.body[1].exprs[1].a.k, "Call")

    -- A literal key that is no identifier does not break the scanner.

    T.eq(table.concat(secretUses("t.x = 1\nt[\"[\"] = 1\nreturn t.x + 1", { "x" }), "; "), "")
end)
