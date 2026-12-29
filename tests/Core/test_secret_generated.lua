local A = require("lua_ast")
local stub = require("stub")
local check = require("lua_check")
local secretUses = require("secret_uses")

-- The secret-use scanner judged by running (docs/tasks/secret-scanner-model.yaml). Guards and
-- reads are built from parts. A read is a use of v in one of READ_FORMS ("@" is v), with v
-- alone in brackets 0 to 2 deep, or the whole read in brackets. Each case runs under LuaJIT
-- inside `function(v, z, ok, w, t)`, with v and z each plain or stub.Secret, ok and w each true
-- or false. The run models the client: every operand an operation reads, every value a truth
-- test reads, every called iterator and every method a call looks up passes through a check
-- that raises on a secret (lua_ast's printer places it), at the point LuaJIT reads it. A case that raises on some run must
-- be reported. A case that never raises may be reported too, since the scanner only trusts
-- what it can prove. With v and z both plain no case may raise. Every case is also checked
-- against LuaJIT's own parse (lua_check).

local READ_FORMS = { "@ > 0", "0 < @", "@ == 2", "2 ~= @", "@ + 1", "1 - @", '@ .. "x"', "#@", "-@", "@[1]",
    "@:f()", "@.x", "not @" }

local function readVariants()
    local out = {}
    for _, r in ipairs(READ_FORMS) do
        out[#out + 1] = r:gsub("@", "v")
        out[#out + 1] = r:gsub("@", "(v)")
        out[#out + 1] = r:gsub("@", "((v))")
        out[#out + 1] = "(" .. r:gsub("@", "v") .. ")"
    end
    return out
end

-- Expression guards: { lines before, the test with any prefix, the join }.
local EXPR_GUARDS = {
    { "", "secret(v)", "or" },
    { "", "not plain(v)", "or" },
    { "", "not secret(v)", "and" },
    { "", "plain(v)", "and" },
    { "", "(secret(v))", "or" },
    { "", "((not plain(v)))", "or" },
    { "", "(not secret(v))", "and" },
    { "", "(plain(v))", "and" },
    { "", "ok or secret(v)", "or" },
    { "", "ok and not secret(v)", "and" },
    { "local s = secret(v)\n", "s", "or" },
    { "local s = secret(v)\n", "not s", "and" },
    { "local s = secret(v)\nlocal w = 1\n", "s", "or" },
    { "local s = (secret(v))\n", "s", "or" },
    { "local function g()\nlocal s = 1\nend\nlocal s = secret(v)\n", "s", "or" },
    { "", "ok and secret(v)", "or" },
    { "", "ok and not plain(v)", "or" },
    { "", "x and y and secret(v)", "or" },
    { "", "(ok and secret(v))", "or" },
    { "", "not secret(v)", "or" },
    { "", "secret(v)", "and" },
    { "", "plain(v)", "or" },
    { "", "not plain(v)", "and" },
    { "", "not (secret(v))", "or" },
    { "", "not not plain(v)", "or" },
    { "", "not not secret(v)", "and" },
    { "", "false == secret(v)", "or" },
    { "", "secret(v) == false", "or" },
    { "", "x ~= secret(v)", "or" },
    { "", "f(secret(v))", "or" },
    { "", "x .. secret(v)", "or" },
    { "", "false == plain(v)", "and" },
    { "local s = secret(v)\nand ok\n", "s", "or" },
    { "local s = secret(v) and ok\n", "s", "or" },
    { "local s = ok and secret(v)\n", "s", "or" },
    { "local s = secret(v)\n== false\n", "s", "or" },
    { "local s = not secret(v)\n", "s", "or" },
    { "local s = secret(v)\n", "not s", "or" },
    { "local s = secret(v)\ns = false\n", "s", "or" },
    { "local s = secret(v)\ns, w = false, 1\n", "s", "or" },
    { "local s = secret(v)\nlocal s = false\n", "s", "or" },
    { "local s = secret(v)\nv = w\n", "s", "or" },
    { "local s = secret(v)\nlocal w = 1\ns = w\n", "s", "or" },
    { "do\nlocal s = secret(v)\nend\n", "s", "or" },
    { "local function q() v = z end\nlocal s, b = secret(v), q()\n", "s", "or" },
    { "local s, b = secret(v), 1\n", "s", "or" },
}

local JOINS = {
    function(j) return " " .. j .. " " end,
    function(j) return " " .. j .. "\n" end,
    function(j) return "\n" .. j .. " " end,
}

local EXPR_PLACES = {
    function(e) return "if " .. e .. " then return end" end,
    function(e) return "local a = " .. e end,
    function(e) return "return " .. e end,
}

-- Statement guards: { lines before the read, lines after it }; the read is "local a = R"
-- between them.
local STMT_GUARDS = {
    { "if secret(v) then return end\n", "" },
    { "if not plain(v) then return end\n", "" },
    { "if secret(v) or ok then return end\n", "" },
    { "local s = secret(v)\nif s then return end\n", "" },
    { "local s = secret(v)\nlocal w = 1\nif s then return end\n", "" },
    { "if not secret(v) then\n", "\nend" },
    { "if plain(v) and ok then\n", "\nend" },
    { "if secret(v) then g() else\n", "\nend" },
    { "local function g()\nlocal s = 1\nend\nlocal s = secret(v)\nif s then return end\n", "" },
    { "", "" },
    { "if ok then return end\n", "" },
    { "if ok and secret(v) then return end\n", "" },
    { "if not secret(v) then return end\n", "" },
    { "if secret(v) then y = 1 end\n", "" },
    { "if secret(v) then return end\nv = w\n", "" },
    { "if secret(v) then return end\nwhile w do\n", "\nv = w\nend" },
    { "if secret(v) then return end\nfor _, v in ipairs({ z }) do\n", "\nend" },
    { "if not secret(v) or ok then\n", "\nend" },
    { "if secret(v) then\n", "\nend" },
    { "local s = secret(v)\nand ok\nif s then return end\n", "" },
    { "local s = secret(v)\ns = false\nif s then return end\n", "" },
    { "local s = secret(v)\nwhile w do\nif s then return end\n", "\ns = false\nend" },
}

-- Whole cases around a read R: the forms reviews found and the families around them.
local FAMILIES = {

    -- Shadowing by a parameter, a local or a for variable.

    "local s = secret(v)\nlocal function q(v)\nif s then return end\nlocal a = R\nend\nq(z)",
    "local s = secret(v)\nlocal function q(v) return s or R end\nreturn q(z)",
    "if secret(v) then return end\nlocal function q(v)\nlocal a = R\nend\nq(z)",
    "if secret(v) then return end\nlocal q = function(v) return R end\nreturn q(z)",
    "if secret(v) then return end\ndo\nlocal v = z\nlocal a = R\nend",
    "if secret(v) then return end\nlocal v = z\nlocal a = R",
    "if secret(v) then return end\nlocal b, v = 1, z\nlocal a = R",
    "if secret(v) then return end\nfor _, v in ipairs({ z }) do\nlocal a = R\nend",
    "if secret(v) then return end\nfor v = 1, 2 do\nlocal a = R\nend",
    "local s = secret(v)\nfor _, s in ipairs({ false }) do\nif s then return end\nlocal a = R\nend",
    "local s = secret(v)\ndo\nlocal s = false\nif s then return end\nlocal a = R\nend",

    -- Multiple and indexed assignment, conflicting targets included.

    "local s = secret(v)\ns, t[1] = false, 1\nif s then return end\nlocal a = R",
    "local s = secret(v)\nt[1], s = 1, false\nif s then return end\nlocal a = R",
    "if secret(v) then return end\nt[1], v = 1, z\nlocal a = R",
    "if secret(v) then return end\nv, t[1] = z, 1\nlocal a = R",
    "local s = secret(v)\nv, t.k = z, 1\nif s then return end\nlocal a = R",
    "local s = secret(v)\nt.k, v = 1, z\nif s then return end\nlocal a = R",
    "local s = secret(v)\nlocal b = 1\nb, s = 2, false\nif s then return end\nlocal a = R",
    "if secret(v) then return end\nv, v = z, 1\nlocal a = R",
    "if secret(v) then return end\nv, v = 1, z\nlocal a = R",
    "if secret(z) then return end\nv, v = z, 1\nlocal a = R",
    "if secret(z) then return end\nv, v = 1, z\nlocal a = R",

    -- A stored test with a later initialiser that changes the value.

    "local function q() v = z end\nlocal s, b = secret(v), q()\nif s then return end\nlocal a = R",
    "local function q() v = z end\nlocal s, b = secret(v), pcall(q)\nif s then return end\nlocal a = R",
    "local function q() v = z end\nlocal s, b = plain(v), q()\nif not s then return end\nlocal a = R",

    -- Loops: the value assigned in the body or the condition, the read in either.

    "if secret(v) then return end\nwhile R do\nv = z\nend",
    "if secret(v) then return end\nlocal n = 0\nwhile n < 2 do\nn = n + 1\nlocal a = R\nv = z\nend",
    "if secret(v) then return end\nlocal n = 0\nrepeat\nn = n + 1\nlocal a = R\nv = z\nuntil n > 1",
    "if secret(v) then return end\nlocal n = 0\nrepeat\nn = n + 1\nv = z\nuntil R or n > 1",
    "repeat\nuntil (R)",
    "if secret(v) then return end\nrepeat\nuntil (R)",
    "if secret(v) then return end\nfor i = 1, 2 do\nlocal a = R\nv = z\nend",
    "if secret(v) then return end\nfor _ in ipairs({ 1, 2 }) do\nlocal a = R\nv = z\nend",
    "local n = 0\nwhile n < 2 do\nn = n + 1\nif secret(v) then break end\nlocal a = R\nv = z\nend",
    "local s = secret(v)\nlocal n = 0\nwhile n < 2 do\nn = n + 1\nif s then return end\nlocal a = R\nv = z\nend",
    "local s = secret(v)\nlocal n = 0\nwhile n < 2 do\nn = n + 1\nif s then return end\nlocal a = R\ns = false\nend",
    "for i = 1, 2 do\nif secret(v) then return end\nlocal a = R\nend",
    "if secret(v) then return end\nwhile w do\nlocal a = R\nbreak\nend\nlocal b = R",

    -- A generic for's iterator, called at the head even when the body never runs.

    "if secret(v) then return end\nlocal function q() v = z end\nfor _ in q do end\nlocal a = R",
    "if secret(v) then return end\nlocal function q() v = z end\nfor _ in q, nil do end\nlocal a = R",
    "if secret(v) then return end\nlocal function q() v = z end\nfor _ in q do\nlocal a = R\nend",
    "if secret(v) then return end\nlocal q = function() v = z end\nfor _, _ in q, t, nil do end\nlocal a = R",
    "if secret(v) then return end\nfor _ in z do end\nlocal a = R",

    -- Closures called after the value changes.

    "if secret(v) then return end\nlocal function q() return R end\nv = z\nreturn q()",
    "if secret(v) then return end\nlocal function q() return R end\nreturn q()",
    "local function q()\nif secret(v) then return end\nreturn R\nend\nv = z\nreturn q()",
    "if secret(v) then return end\nlocal function q() v = z end\nq()\nlocal a = R",
    "local s = secret(v)\nlocal function q()\nif s then return end\nreturn R\nend\nv = z\nreturn q()",
    "if secret(v) then return end\nlocal q = function() v = z end\nq()\nif secret(v) then return end\nlocal a = R",

    -- goto and labels.

    "goto l\nif secret(v) then return end\n::l::\nlocal a = R",
    "if ok then goto l end\nif secret(v) then return end\n::l::\nlocal a = R",
    "do\nif secret(v) then goto l end\nlocal a = R\nend\n::l::",
    "for i = 1, 2 do\nif secret(v) then goto c end\nlocal a = R\n::c::\nend",
    "local n = 0\n::top::\nn = n + 1\nif n > 1 then\nlocal a = R\nreturn\nend\nif secret(v) then return end\nv = z\ngoto top",
    "if secret(v) then goto l end\n::l::\nlocal a = R",

    -- Method calls: the receiver and the method's field.

    "if t:secret(v) then return end\nlocal a = R",
    "if secret(v) then return end\nt:g()\nlocal a = R",
    "if secret(v) then return end\nlocal a = t:g(R)",
    "if secret(v) then return end\nt.v = z\nlocal a = t:v()\nlocal b = R",
    "t.v = v\nif secret(t.v) then return end\nlocal a = t.v and R",

    -- A table field holding the test.

    "t.s = secret(v)\nif t.s then return end\nlocal a = R",
    "local q = { s = secret(v) }\nif q.s then return end\nlocal a = R",
    "t.s = secret(v)\nt.s = false\nif t.s then return end\nlocal a = R",
    "local q = { s = secret(v) }\nq.s = ok\nif q.s then return end\nlocal a = R",

    -- The parser's forms: a table or string argument ends its call; a carriage return ends a
    -- comment; goto as a name; hex fractions; \z and escaped line breaks; odd literal keys.

    "local q = function() return false end\nlocal a = q{} or R",
    "local q = function() return false end\nlocal a = q'x' or R",
    "local q = function() return true end\nif secret(v) then return end\nlocal a = q{} and R",
    "if secret(v) then return end\n-- c\rv = z\nlocal a = R",
    "if secret(v) then return end\n--[[ c\r]] v = z\nlocal a = R",
    "if secret(v) then return end\nlocal goto = z\nv = goto\nlocal a = R",
    "if secret(v) then return end\nlocal h = 0x1.8p1 + 0xA.8 - 0x1p-2\nlocal a = R",
    "if secret(v) then return end\nlocal s = \"a\\z\n   b\" v = z\nlocal a = R",
    "if secret(v) then return end\nlocal s = \"a\\\r\nb\" v = z\nlocal a = R",
    "if secret(v) then return end\nt[\"[\"] = 1\nlocal a = R",

    -- Literal keys are their exact fields.

    "t.v = v\nif secret(t.v) then return end\nt[\"\\118\"] = z\nlocal a = t.v and R",
    "if secret(v) then return end\nt[\"v\"] = z\nlocal a = t[(\"v\")] + 1\nlocal b = R",
    "if secret(v) then return end\nt.v = z\nlocal a = t[ [=[v]=] ] + 1\nlocal b = R",

    -- Cannot verify: each is reported wherever it appears.

    "if secret(v) then return end\n_G.v = z\nlocal a = R",
    "if secret(v) then return end\nlocal e = _G\nlocal a = R",
    "if secret(v) then return end\nrawset(t, \"v\", z)\nlocal a = t.v + 1\nlocal b = R",
    "if secret(v) then return end\nlocal q = rawget(t, \"q\")\nlocal a = R",
    "if secret(v) then return end\nlocal u = setmetatable({}, { __newindex = function() v = z end })\nu.q = 1\nlocal a = R",
    "if secret(v) then return end\nlocal m = getmetatable(t)\nlocal a = R",
    "if secret(v) then return end\nsetfenv(1, getfenv(1))\nlocal a = R",
    "if secret(v) then return end\ntype = function() v = z end\nlocal b = type(1)\nlocal a = R",
    "if secret(v) then return end\nlocal type = function() v = z end\nlocal b = type(1)\nlocal a = R",
    "if secret(v) then return end\nlocal function q(secret) return secret end\nlocal a = R",
    "if secret(v) then return end\nmath.v = z\nlocal a = R + math.v",
    "if secret(v) then return end\nmath.floor = z\nlocal a = math.floor + 1\nlocal b = R",
    "local u = setmetatable({}, { __newindex = function() v = z end })\nif secret(v) then return end\nu.q = 1\nlocal a = R",
    "if secret(v) then return end\nt.v = z\nlocal k = \"v\"\nlocal a = t[k] + 1\nlocal b = R",
    "if secret(v) then return end\nlocal a = t.v\nlocal k = 1\nt[k] = z\nlocal b = R",

    -- Library tables: a member is plain, any other field is scanned.

    "if secret(v) then return end\nlocal a = math.v + 1\nlocal b = R",
    "if secret(v) then return end\nlocal a = math.floor(1.5) + 1\nlocal b = R",

    -- A parameter starts unknown, whatever its callers pass.

    "if secret(v) then return end\nlocal function q(b)\nlocal c = b + 1\nb = v\nreturn c\nend\nlocal a = q(z)\nlocal d = R",
}

-- Whole cases with no read slot: a call in the statement changes what the statement reads.
-- LuaJIT reads a local left operand, or a local indexed table, after the right side's call; it
-- copies a concatenation's operands first; an assignment's target table is read before its
-- right side.
local SINGLES = {
    "local function q() v = z return 2 end\nif secret(v) then return end\nreturn v + q()",
    "local function q() v = z return 2 end\nif secret(v) then return end\nreturn v > q()",
    "local function q() v = z return 2 end\nif secret(v) then return end\nreturn v == q()",
    "local function q() v = z return 2 end\nif secret(v) then return end\nreturn (v) - q()",
    "local function q() v = z return 1 end\nif secret(v) then return end\nreturn v[q()]",
    "local function q() v = z return \"x\" end\nif secret(v) then return end\nreturn v .. q()",
    "local function q() v = z return 2 end\nif secret(v) then return end\nreturn q() + v",
    "local function q() t.row = { v = z } return 2 end\nt.row = { v = 1 }\nt.row.v = q() + 1\nreturn t.row.v + 1",
}

local function generated()
    local cases = {}
    for _, c in ipairs(SINGLES) do cases[#cases + 1] = c end
    local reads = readVariants()
    for _, g in ipairs(EXPR_GUARDS) do
        for _, join in ipairs(JOINS) do
            for _, place in ipairs(EXPR_PLACES) do
                for _, r in ipairs(reads) do
                    cases[#cases + 1] = g[1] .. place(g[2] .. join(g[3]) .. r)
                end
            end
        end
    end
    for _, g in ipairs(STMT_GUARDS) do
        for _, r in ipairs(reads) do cases[#cases + 1] = g[1] .. "local a = " .. r .. g[2] end
    end
    for _, f in ipairs(FAMILIES) do
        for _, r in ipairs(reads) do cases[#cases + 1] = (f:gsub("R", function() return r end)) end
    end
    return cases
end

local function wrap(src) return "return function(v, z, ok, w, t)\n" .. src .. "\nend" end

-- The client's rule: a secret read by an operation or a truth test, called as an iterator or
-- looked up as a method raises.
local RAISED = {}
local function check1(a)
    if issecretvalue(a) then error(RAISED, 2) end
    return a
end

local function iter(f, ...) return check1(f), ... end

local function method(o, n)
    local m = check1(o[n])
    return function(...) return m(o, ...) end
end

local HOOKS = {
    late = true,
    use = function(s) return "__U(" .. s .. ")" end,
    test = function(s) return "__U(" .. s .. ")" end,
    iter = function(s) return "__G(" .. s .. ")" end,
    method = function(o, n, args) return "__M(" .. o .. ", \"" .. n .. "\")(" .. args .. ")" end,
}

local METHODS = { __index = { secret = function(_, a) return issecretvalue(a) end, g = function() end } }

local function env(zs)
    local e = {
        __U = check1, __G = iter, __M = method, ipairs = ipairs, type = type, pcall = pcall, select = select,
        rawset = rawset, rawget = rawget, setmetatable = setmetatable, getmetatable = getmetatable,
        setfenv = function() end, getfenv = function() end,
        math = { floor = math.floor, v = zs and stub.Secret(3) or 3 },
        secret = function(a) return issecretvalue(a) end,
        plain = function(a) return type(a) == "number" and not issecretvalue(a) end,
        f = function(...) return ... end, g = function() end, x = 1, y = 2,
    }
    e._G = e
    return e
end

-- Each run stops after about 50,000 instructions, so a loop that never ends is not a raise.
local budget = 0
local function hook()
    budget = budget + 1
    if budget > 50 then error("budget", 2) end
end

-- How each run of a case ends: "secret" when it raises on a secret.
local function runs(fn, vs, zs, out)
    for _, ok in ipairs({ true, false }) do
        for _, w in ipairs({ true, false }) do
            setfenv(fn, env(zs))
            local inner = fn()
            local v = vs and stub.Secret(2) or 2
            local z = zs and stub.Secret(1) or 1
            budget = 0
            debug.sethook(hook, "", 1000)
            local done, err = pcall(inner, v, z, ok, w, setmetatable({}, METHODS))
            debug.sethook()
            if not done and err == RAISED then out.secret = true
            elseif not done then out.other = true end
        end
    end
end

T.test("generated: every case is LuaJIT's own parse, and every case that raises with a secret is reported", function()
    local cases = generated()
    local missed, misread, plainRaise = {}, {}, {}
    local raising, extra, other = 0, 0, 0
    jit.off()
    jit.flush()
    for _, c in ipairs(cases) do
        local err = check(wrap(c))
        if err then
            misread[#misread + 1] = c:gsub("[\r\n]", " | ") .. " -> " .. err
        else
            local reported = #secretUses(wrap(c), { "v", "z" }) > 0
            local fn = assert(loadstring(A.print(assert(A.parse(wrap(c))), HOOKS)))
            local plainRun, out = {}, {}
            runs(fn, false, false, plainRun)
            if plainRun.secret then plainRaise[#plainRaise + 1] = c:gsub("[\r\n]", " | ") end
            if plainRun.other then other = other + 1 end
            runs(fn, true, true, out)
            runs(fn, true, false, out)
            runs(fn, false, true, out)
            if out.secret then
                raising = raising + 1
                if not reported then missed[#missed + 1] = c:gsub("[\r\n]", " | ") end
            elseif reported then
                extra = extra + 1
            end
        end
    end
    jit.on()
    print(string.format("  %d cases (%d families): %d raise, %d raise and are reported, %d do not raise and are"
        .. " reported; %d raise another error with all inputs plain", #cases, #FAMILIES, raising, raising - #missed,
        extra, other))
    T.eq(table.concat(misread, "\n"), "", "generated cases the parser misreads")
    T.eq(table.concat(plainRaise, "\n"), "", "cases that raise on a secret with every input plain")
    T.eq(#missed .. " missed\n" .. table.concat(missed, "\n", 1, math.min(#missed, 20)), "0 missed\n",
        "cases that raise with a secret and are not reported")
end)
