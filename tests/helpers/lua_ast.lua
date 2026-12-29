-- A Lua 5.1 parser with LuaJIT's goto and labels, for the source scans. require("lua_ast")
-- returns { parse, print, tokens, value }.
--
-- parse(src) returns the chunk as a function node, or nil and an error. Every Name node
-- carries decl, the declaration it resolves to (nil for a free name), and within, the function
-- node it sits in. A declaration is { id, name, within, kind }. Every node carries line; a
-- function node also carries last, the line of its end.
--
-- print(fn, hooks) writes a chunk back as Lua, with every operation bracketed. Without hooks
-- it compiles to the same bytecode as the source (test_lua_ast checks this).
-- hooks.use(text) and hooks.test(text) wrap an operand an operation reads or truth-tests;
-- hooks.method(obj, name, args) writes a method call; hooks.iter(text) wraps a generic for's
-- only iterator expression.
--
-- value(node) is the value of a String or Number node, or nil where it has none in plain Lua.

-- goto is a name to LuaJIT except at the start of a statement followed by a name.
local KEYWORDS = {}
for w in ("and break do else elseif end false for function if in local nil not or repeat return then true until while")
        :gmatch("%a+") do
    KEYWORDS[w] = true
end

-- LuaJIT's lexer classes: an identifier byte (bytes from 128 up included), a space.
local IDENT, SPACE = {}, {}
for b = 0, 255 do
    local c = string.char(b)
    IDENT[b] = c:match("[%w_]") ~= nil or b >= 128
    SPACE[b] = c:match("%s") ~= nil
end
local CR, LF, BSLASH = 13, 10, 92

local function tokens(src)
    local out, i, line, n = {}, 1, 1, #src
    local byte = string.byte
    local function add(t, v) out[#out + 1] = { t = t, v = v, line = line } end

    -- Past one line break at i (\n, \r, \r\n or \n\r), counted.
    local function newline(j)
        local c = byte(src, j)
        local d = byte(src, j + 1)
        line = line + 1
        if (d == CR or d == LF) and d ~= c then return j + 2 end
        return j + 1
    end

    -- Past a long bracket's body opening at i with level lvl, or nil.
    local function long(j, lvl)
        local close = "]" .. lvl .. "]"
        while j <= n do
            local c = byte(src, j)
            if c == CR or c == LF then
                j = newline(j)
            elseif c == 93 and src:sub(j, j + #close - 1) == close then
                return j + #close
            else
                j = j + 1
            end
        end
    end

    while i <= n do
        local b = byte(src, i)
        local c = string.char(b)
        if b == CR or b == LF then
            i = newline(i)
        elseif SPACE[b] then
            i = i + 1
        elseif src:sub(i, i + 1) == "--" then
            local lvl = src:match("^%-%-%[(=*)%[", i)
            if lvl then
                local e = long(i + 4 + #lvl, lvl)
                if not e then return nil, "unfinished long comment at line " .. line end
                i = e
            else
                while i <= n and byte(src, i) ~= CR and byte(src, i) ~= LF do i = i + 1 end
            end
        elseif src:match("^%[=*%[", i) then
            local lvl = src:match("^%[(=*)%[", i)
            local from = line
            local e = long(i + 2 + #lvl, lvl)
            if not e then return nil, "unfinished long string at line " .. line end
            out[#out + 1] = { t = "str", v = src:sub(i, e - 1), line = from }
            i = e
        elseif c == '"' or c == "'" then
            local from, j = line, i + 1
            while true do
                local d = byte(src, j)
                if not d or d == CR or d == LF then return nil, "unfinished string at line " .. line end
                if d == b then break end
                if d == BSLASH then
                    local e = byte(src, j + 1)
                    if e == CR or e == LF then
                        j = newline(j + 1)
                    elseif e == 122 then
                        j = j + 2
                        while j <= n and SPACE[byte(src, j)] do
                            if byte(src, j) == CR or byte(src, j) == LF then j = newline(j) else j = j + 1 end
                        end
                    else
                        j = j + 2
                    end
                else
                    j = j + 1
                end
            end
            out[#out + 1] = { t = "str", v = src:sub(i, j), line = from }
            i = j + 1
        elseif c:match("[%a_]") or b >= 128 then
            local j = i
            while j <= n and IDENT[byte(src, j)] do j = j + 1 end
            local w = src:sub(i, j - 1)
            add(KEYWORDS[w] and "kw" or "name", w)
            i = j
        elseif c:match("%d") or (c == "." and src:sub(i + 1, i + 1):match("%d")) then

            -- LuaJIT's lex_number: identifier bytes and dots, and a sign right after the
            -- exponent letter (e, or p after 0x).
            local xp = (c == "0" and src:sub(i + 1, i + 1):lower() == "x") and "p" or "e"
            local j, prev = i, nil
            while j <= n do
                local d = src:sub(j, j)
                if IDENT[byte(d)] or d == "." or ((d == "-" or d == "+") and prev == xp) then
                    prev = d:lower()
                    j = j + 1
                else
                    break
                end
            end
            add("num", src:sub(i, j - 1))
            i = j
        else
            local op = src:match("^%.%.%.", i) or src:match("^[=~<>]=", i) or src:match("^%.%.", i)
                or src:match("^::", i) or c
            if not op:match("^[-+*/%%^#=~<>(){}%[%];:,.]") and op ~= "..." and op ~= ".." then
                return nil, "unexpected character " .. op .. " at line " .. line
            end
            add("op", op)
            i = i + #op
        end
    end
    add("eof", "<eof>")
    return out
end

-- == The parser ==

local BINARY = {
    ["or"] = { 1, 1 }, ["and"] = { 2, 2 },
    ["<"] = { 3, 3 }, [">"] = { 3, 3 }, ["<="] = { 3, 3 }, [">="] = { 3, 3 }, ["~="] = { 3, 3 }, ["=="] = { 3, 3 },
    [".."] = { 5, 4 }, ["+"] = { 6, 6 }, ["-"] = { 6, 6 }, ["*"] = { 7, 7 }, ["/"] = { 7, 7 }, ["%"] = { 7, 7 },
    ["^"] = { 10, 9 },
}
local UNARY_PRIORITY = 8

local function parse(src)
    local tk, err = tokens(src)
    if not tk then return nil, err end
    local p, nextId = 1, 0
    local scopes, fn = {}, nil

    local function peek() return tk[p] end
    local function fail(msg)
        error({ parse = msg .. " at line " .. tk[p].line .. " near '" .. tk[p].v .. "'" }, 0)
    end
    local function check(v) return tk[p].v == v and tk[p].t ~= "str" end
    local function accept(v)
        if check(v) then p = p + 1 return true end
        return false
    end
    local function expect(v)
        if not accept(v) then fail("'" .. v .. "' expected") end
    end
    local function name()
        if tk[p].t ~= "name" then fail("name expected") end
        p = p + 1
        return tk[p - 1].v
    end

    local function open() scopes[#scopes + 1] = {} end
    local function close() scopes[#scopes] = nil end
    local function declare(n, kind, line)
        nextId = nextId + 1
        local d = { id = nextId, name = n, within = fn, kind = kind, line = line }
        scopes[#scopes][n] = d
        return d
    end
    local function resolve(n)
        for i = #scopes, 1, -1 do
            local d = scopes[i][n]
            if d then return d end
        end
    end

    local block, expr, tableCons

    local function funcBody(line, method)
        local node = { k = "Function", params = {}, line = line, parent = fn }
        local outer = fn
        fn = node
        open()
        if method then node.params[1] = declare("self", "param", line) end
        expect("(")
        if not check(")") then
            repeat
                if accept("...") then
                    node.vararg = true
                    break
                end
                node.params[#node.params + 1] = declare(name(), "param", line)
            until not accept(",")
        end
        expect(")")
        node.body = block()
        node.last = tk[p].line
        expect("end")
        close()
        fn = outer
        return node
    end

    local function args()
        local line = tk[p].line
        if tk[p].t == "str" then
            p = p + 1
            return { { k = "String", v = tk[p - 1].v, line = line } }
        elseif check("{") then
            return { tableCons() }
        end
        expect("(")
        local list = {}
        if not check(")") then
            repeat list[#list + 1] = expr() until not accept(",")
        end
        expect(")")
        return list
    end

    local function primary()
        local t = tk[p]
        if t.t == "name" then
            p = p + 1
            return { k = "Name", name = t.v, decl = resolve(t.v), within = fn, line = t.line }
        elseif accept("(") then
            local e = expr()
            expect(")")
            return { k = "Paren", e = e, line = t.line }
        end
        fail("unexpected symbol")
    end

    local function suffixed()
        local e = primary()
        while true do
            local t = tk[p]
            if check(".") then
                p = p + 1
                e = { k = "Index", obj = e, key = { k = "String", v = '"' .. name() .. '"', line = t.line }, field = tk[p - 1].v,
                    line = t.line }
            elseif check("[") then
                p = p + 1
                local key = expr()
                expect("]")
                local field = key.k == "String" and key.v:match("^[\"'](.*)[\"']$") or nil
                e = { k = "Index", obj = e, key = key, field = field, bracket = true, line = t.line }
            elseif check(":") then
                p = p + 1
                local m = name()
                e = { k = "Method", obj = e, name = m, args = args(), line = t.line }
            elseif check("(") or check("{") or t.t == "str" then
                e = { k = "Call", fn = e, args = args(), line = t.line }
            else
                return e
            end
        end
    end

    tableCons = function()
        local line = tk[p].line
        expect("{")
        local items = {}
        while not check("}") do
            if check("[") then
                p = p + 1
                local key = expr()
                expect("]")
                expect("=")
                items[#items + 1] = { key = key, value = expr() }
            elseif tk[p].t == "name" and tk[p + 1].v == "=" and tk[p + 1].t == "op" then
                local n = name()
                p = p + 1
                items[#items + 1] = { field = n, value = expr() }
            else
                items[#items + 1] = { value = expr() }
            end
            if not accept(",") and not accept(";") then break end
        end
        expect("}")
        return { k = "Table", items = items, line = line }
    end

    local function simple()
        local t = tk[p]
        if t.t == "num" then
            p = p + 1
            return { k = "Number", v = t.v, line = t.line }
        elseif t.t == "str" then
            p = p + 1
            return { k = "String", v = t.v, line = t.line }
        elseif t.t == "kw" and (t.v == "nil" or t.v == "true" or t.v == "false") then
            p = p + 1
            return { k = "Const", v = t.v, line = t.line }
        elseif check("...") then
            p = p + 1
            return { k = "Vararg", line = t.line }
        elseif check("{") then
            return tableCons()
        elseif t.t == "kw" and t.v == "function" then
            p = p + 1
            return funcBody(t.line)
        end
        return suffixed()
    end

    local function sub(limit)
        local e
        local t = tk[p]
        if (t.t == "kw" and t.v == "not") or (t.t == "op" and (t.v == "-" or t.v == "#")) then
            p = p + 1
            e = { k = "Unop", op = t.v, a = sub(UNARY_PRIORITY), line = t.line }
        else
            e = simple()
        end
        while true do
            local o = tk[p]
            local pr = (o.t == "op" or o.t == "kw") and BINARY[o.v]
            if not pr or pr[1] <= limit then break end
            p = p + 1
            e = { k = "Binop", op = o.v, a = e, b = sub(pr[2]), line = o.line }
        end
        return e
    end
    expr = function() return sub(0) end

    local function exprList()
        local list = { expr() }
        while accept(",") do list[#list + 1] = expr() end
        return list
    end

    local function isBlockEnd()
        local t = tk[p]
        return t.t == "eof" or (t.t == "kw" and (t.v == "end" or t.v == "else" or t.v == "elseif" or t.v == "until"))
    end

    local function statement()
        local t = tk[p]
        local line = t.line
        if accept(";") then return nil end
        if t.t == "kw" then
            if t.v == "if" then
                p = p + 1
                local node = { k = "If", clauses = {}, line = line }
                local cond = expr()
                expect("then")
                node.clauses[1] = { cond = cond, body = block() }
                while check("elseif") do
                    p = p + 1
                    cond = expr()
                    expect("then")
                    node.clauses[#node.clauses + 1] = { cond = cond, body = block() }
                end
                if accept("else") then node.orelse = block() end
                expect("end")
                return node
            elseif t.v == "while" then
                p = p + 1
                local cond = expr()
                expect("do")
                local body = block()
                expect("end")
                return { k = "While", cond = cond, body = body, line = line }
            elseif t.v == "do" then
                p = p + 1
                local body = block()
                expect("end")
                return { k = "Do", body = body, line = line }
            elseif t.v == "for" then
                p = p + 1
                local first = name()
                if check("=") then
                    p = p + 1
                    local start = expr()
                    expect(",")
                    local stop = expr()
                    local step = accept(",") and expr() or nil
                    expect("do")
                    open()
                    local var = declare(first, "for", line)
                    local body = block()
                    close()
                    expect("end")
                    return { k = "NumFor", var = var, start = start, stop = stop, step = step, body = body, line = line }
                end
                local names = { first }
                while accept(",") do names[#names + 1] = name() end
                expect("in")
                local exprs = exprList()
                expect("do")
                open()
                local vars = {}
                for i, n in ipairs(names) do vars[i] = declare(n, "for", line) end
                local body = block()
                close()
                expect("end")
                return { k = "GenFor", vars = vars, exprs = exprs, body = body, line = line }
            elseif t.v == "repeat" then
                p = p + 1
                open()
                local body = block(true)
                expect("until")
                local cond = expr()
                close()
                return { k = "Repeat", body = body, cond = cond, line = line }
            elseif t.v == "function" then
                p = p + 1
                local n = name()
                local target = { k = "Name", name = n, decl = resolve(n), within = fn, line = line }
                local method = false
                while check(".") or check(":") do
                    local colon = check(":")
                    p = p + 1
                    local f = name()
                    target = { k = "Index", obj = target, key = { k = "String", v = '"' .. f .. '"', line = line },
                        field = f, line = line }
                    if colon then
                        method = true
                        break
                    end
                end
                return { k = "Assign", targets = { target }, exprs = { funcBody(line, method) }, line = line }
            elseif t.v == "local" then
                p = p + 1
                if accept("function") then
                    local d = declare(name(), "local", line)
                    return { k = "LocalFunction", decl = d, func = funcBody(line), line = line }
                end
                local names = { name() }
                while accept(",") do names[#names + 1] = name() end
                local exprs = accept("=") and exprList() or {}
                local decls = {}
                for i, n in ipairs(names) do decls[i] = declare(n, "local", line) end
                return { k = "Local", decls = decls, exprs = exprs, line = line }
            elseif t.v == "return" then
                p = p + 1
                local exprs = {}
                if not isBlockEnd() and not check(";") then exprs = exprList() end
                accept(";")
                if not isBlockEnd() then fail("'end' expected after return") end
                return { k = "Return", exprs = exprs, line = line }
            elseif t.v == "break" then
                p = p + 1
                return { k = "Break", line = line }
            end
        end
        if t.t == "name" and t.v == "goto" and tk[p + 1].t == "name" and tk[p + 1].v ~= "goto" then
            p = p + 1
            return { k = "Goto", label = name(), line = line }
        end
        if accept("::") then
            local n = name()
            expect("::")
            return { k = "Label", name = n, line = line }
        end
        local e = suffixed()
        if check("=") or check(",") then
            local targets = { e }
            while accept(",") do targets[#targets + 1] = suffixed() end
            expect("=")
            for _, tg in ipairs(targets) do
                if tg.k ~= "Name" and tg.k ~= "Index" then fail("cannot assign") end
            end
            return { k = "Assign", targets = targets, exprs = exprList(), line = line }
        end
        if e.k ~= "Call" and e.k ~= "Method" then fail("syntax error") end
        return { k = "CallStat", call = e, line = line }
    end

    -- keep: the caller closes the scope (repeat's condition sees the body's locals).
    block = function(keep)
        if not keep then open() end
        local list = {}
        while not isBlockEnd() do
            local s = statement()
            if s then list[#list + 1] = s end
        end
        if not keep then close() end
        return list
    end

    local ok, res = pcall(function()
        local chunk = { k = "Function", params = {}, vararg = true, line = 1 }
        fn = chunk
        open()
        chunk.body = block()
        chunk.last = tk[p].line
        close()
        if tk[p].t ~= "eof" then fail("'<eof>' expected") end
        return chunk
    end)
    if ok then return res end
    if type(res) == "table" and res.parse then return nil, res.parse end
    error(res, 0)
end

-- == The printer ==

local function printer(hooks)
    local use = hooks.use or function(s) return s end
    local test = hooks.test or use
    local out = {}
    local pexpr, pblock

    local function list(es, f)
        local t = {}
        for i, e in ipairs(es) do t[i] = (f or pexpr)(e) end
        return table.concat(t, ", ")
    end

    -- Whether e calls anything as it is evaluated (a function's body does not run).
    local function calls(e)
        if type(e) ~= "table" or e.k == "Function" then return false end
        if e.k == "Call" or e.k == "Method" then return true end
        for key, child in pairs(e) do
            if key ~= "decl" and key ~= "within" and type(child) == "table" and calls(child) then return true end
        end
        return false
    end

    -- LuaJIT reads a local of the running function that is an operator's left operand, or the
    -- table of an index, where the operator runs: after the right side, calls included. The
    -- late hook prints such an operation inside a closure called with the right side, so the
    -- hooked read runs after it too.
    local function late(a, b)
        if not hooks.late then return false end
        while a.k == "Paren" do a = a.e end
        return a.k == "Name" and a.decl ~= nil and a.decl.within == a.within and calls(b)
    end

    pexpr = function(e, ctx)
        local k = e.k
        if k == "Name" then return e.name
        elseif k == "Number" or k == "String" or k == "Const" then return e.v
        elseif k == "Vararg" then return "..."
        elseif k == "Paren" then return "(" .. pexpr(e.e, ctx) .. ")"
        elseif k == "Function" then
            local ps = {}
            for i, d in ipairs(e.params) do ps[i] = d.name end
            if e.vararg then ps[#ps + 1] = "..." end
            return "function(" .. table.concat(ps, ", ") .. ")\n" .. pblock(e.body) .. "end"
        elseif k == "Table" then
            local items = {}
            for i, it in ipairs(e.items) do
                if it.key then items[i] = "[ " .. use(pexpr(it.key)) .. " ] = " .. pexpr(it.value)
                elseif it.field then items[i] = it.field .. " = " .. pexpr(it.value)
                else items[i] = pexpr(it.value) end
            end
            return "{ " .. table.concat(items, ", ") .. " }"
        elseif k == "Index" then
            if late(e.obj, e.key) then
                return "(function(__k) return " .. use(pexpr(e.obj)) .. "[ " .. use("__k") .. " ] end)(" .. pexpr(e.key) .. ")"
            end
            return use(pexpr(e.obj)) .. "[ " .. use(pexpr(e.key)) .. " ]"
        elseif k == "Call" then
            return use(pexpr(e.fn)) .. "(" .. list(e.args) .. ")"
        elseif k == "Method" then
            if hooks.method then return hooks.method(use(pexpr(e.obj)), e.name, list(e.args)) end
            return use(pexpr(e.obj)) .. ":" .. e.name .. "(" .. list(e.args) .. ")"
        elseif k == "Unop" then
            if e.op == "not" then return "(not " .. test(pexpr(e.a, "test")) .. ")" end
            return "(" .. e.op .. " " .. use(pexpr(e.a)) .. ")"
        elseif k == "Binop" then
            if e.op == "and" or e.op == "or" then
                return "(" .. test(pexpr(e.a, "test")) .. " " .. e.op .. " " .. pexpr(e.b, ctx) .. ")"
            end

            -- A concatenation copies its operands to new slots first, so it reads them in order.

            if e.op ~= ".." and late(e.a, e.b) then
                return "(function(__b) return (" .. use(pexpr(e.a)) .. " " .. e.op .. " " .. use("__b") .. ") end)("
                    .. pexpr(e.b) .. ")"
            end
            return "(" .. use(pexpr(e.a)) .. " " .. e.op .. " " .. use(pexpr(e.b)) .. ")"
        end
        error("cannot print " .. tostring(k))
    end

    local function target(e)
        if e.k == "Name" then return e.name end
        return use(pexpr(e.obj)) .. "[ " .. use(pexpr(e.key)) .. " ]"
    end

    local function stat(s)
        local k = s.k
        if k == "Local" then
            local ns = {}
            for i, d in ipairs(s.decls) do ns[i] = d.name end
            return "local " .. table.concat(ns, ", ") .. (#s.exprs > 0 and (" = " .. list(s.exprs)) or "")
        elseif k == "LocalFunction" then
            return "local " .. pexpr(s.func):gsub("^function", "function " .. s.decl.name, 1)
        elseif k == "Assign" then
            return list(s.targets, target) .. " = " .. list(s.exprs)
        elseif k == "CallStat" then
            return pexpr(s.call)
        elseif k == "Do" then
            return "do\n" .. pblock(s.body) .. "end"
        elseif k == "While" then
            return "while " .. test(pexpr(s.cond, "test")) .. " do\n" .. pblock(s.body) .. "end"
        elseif k == "Repeat" then
            return "repeat\n" .. pblock(s.body) .. "until " .. test(pexpr(s.cond, "test"))
        elseif k == "If" then
            local parts = {}
            for i, c in ipairs(s.clauses) do
                parts[#parts + 1] = (i == 1 and "if " or "elseif ") .. test(pexpr(c.cond, "test")) .. " then\n" .. pblock(c.body)
            end
            if s.orelse then parts[#parts + 1] = "else\n" .. pblock(s.orelse) end
            return table.concat(parts) .. "end"
        elseif k == "NumFor" then
            return "for " .. s.var.name .. " = " .. use(pexpr(s.start)) .. ", " .. use(pexpr(s.stop))
                .. (s.step and (", " .. use(pexpr(s.step))) or "") .. " do\n" .. pblock(s.body) .. "end"
        elseif k == "GenFor" then
            local ns = {}
            for i, d in ipairs(s.vars) do ns[i] = d.name end
            local first = pexpr(s.exprs[1])
            if #s.exprs == 1 then first = (hooks.iter or use)(first) else first = use(first) end
            local rest = {}
            for i = 2, #s.exprs do rest[#rest + 1] = ", " .. pexpr(s.exprs[i]) end
            return "for " .. table.concat(ns, ", ") .. " in " .. first .. table.concat(rest) .. " do\n" .. pblock(s.body)
                .. "end"
        elseif k == "Return" then
            return "do return " .. list(s.exprs) .. " end"
        elseif k == "Break" then
            return "do break end"
        elseif k == "Goto" then
            return "goto " .. s.label
        elseif k == "Label" then
            return "::" .. s.name .. "::"
        end
        error("cannot print " .. tostring(k))
    end

    pblock = function(b)
        local t = {}
        for i, s in ipairs(b) do t[i] = stat(s) .. "\n" end
        return table.concat(t)
    end
    return function(chunk) return pblock(chunk.body) end
end

local function print(chunk, hooks) return printer(hooks or {})(chunk) end

local function value(node)
    if node.k == "Number" then return tonumber(node.v) end
    if node.k ~= "String" then return nil end
    local f = loadstring("return " .. node.v)
    if not f then return nil end
    setfenv(f, {})
    local ok, v = pcall(f)
    if ok and type(v) == "string" then return v end
end

return { parse = parse, print = print, tokens = tokens, value = value }
