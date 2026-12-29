-- The secret-use scanner shared by the source scans. require("secret_uses") returns
-- secretUses(src, names): the reads of possibly secret values in src that the scanner cannot
-- prove plain, each "chain: line text", and every construct it cannot reason about, each
-- "cannot verify <what>: line text". docs/tasks/secret-scanner-model.yaml is its contract and
-- states its scope.
--
-- == What is possibly secret ==
--
-- A binding (a local, a parameter or a for variable) or a free name whose name is in names;
-- a field access whose field is in names (state.ni), a literal key counting as that exact
-- field (t["ni"], t[1]); any index of a name X when names holds "X.*"; every result of a call
-- whose callee's last name is in names as "name()" or matches "Prefix*()" (the names past an
-- expression list take the last call's later results); and any binding or free name assigned
-- an expression that can carry one of those whole (the value itself, in brackets, or an
-- operand of and/or).
--
-- == What is a read ==
--
-- A truth test (an if, elseif, while or until condition, an operand of not, the left operand
-- of and/or, and the right operand where the whole and/or is itself read), a comparison,
-- arithmetic, a concatenation, a length, a unary minus, a numeric for bound, indexing the
-- value, calling it (a generic for's iterator included), a method call on it or of it
-- (t:v() reads t and t.v), or using it as a key. Handing the value on whole (an argument, a
-- return, an assignment, a table value) is not a read.
--
-- == What makes a read safe ==
--
-- Only a fact "this value is plain here", held in a state that flows forward through each
-- function. Facts come from conditions, and only from this closed grammar:
--   secret(R)          false: R plain
--   plain(R)           true: R plain
--   s                  a local bound by `local s = secret(R)` or `local s = plain(R)`, the
--                      statement's only initialiser
--   not C, (C), C and C, C or C, combined by their exact boolean meaning
-- R is a name or a field chain with literal keys. secret and plain count only as free names.
-- An if branch, an elseif, an else, the code after an if whose other branches all exit
-- (return, break, goto), a while body and the code after a loop take the facts that hold on
-- every path into them. A single assignment of a plain value (a constant, a table, a
-- function, the result of an operator, or a value known plain) gives its target a fact.
--
-- == Where facts die ==
--
-- At an assignment to the value or the stored test (a multiple assignment gives no target a
-- fact; a write through a field kills every chain holding that field, through a computed
-- index every chain); a local or for variable declared again; the head of a loop that
-- assigns it anywhere in its body or condition; every label; the start of every function, so
-- a closure inherits nothing and a parameter starts unknown. A field chain, a free name and a
-- binding that a nested function assigns lose their facts at every call except a few pure
-- builtins, and at a generic for's head, where the iterator is called. Within a statement
-- that holds such a call, they are unknown for every read the call does not enclose, before
-- or after it, and an assignment gives them no fact.
--
-- == Cannot verify ==
--
-- Reported wherever it appears in the scanned code, whatever the names:
--   _G, except as rawget(_G, "S") with S a literal that names nothing tracked
--   rawget in any other form; rawset, getfenv, setfenv, setmetatable, getmetatable
--   a computed index (a key that is not a string or integer literal) on a name the scan
--     lists as X.*, or on a table whose tracked field the code names (state.ni, state[k]),
--     any computed index on the way counting as any element (auras[i].ni, auras[j][k])
--   rebinding a trusted name: assigning a free secret, plain or pure builtin, or declaring a
--     local, parameter or for variable of that name
--   a write to a field of a standard library table (math.x = ...)

local A = require("lua_ast")

-- Trusted free names: the tests and the builtins that call nothing back.
local PURE = { secret = true, plain = true, type = true, select = true, issecretvalue = true, rawequal = true,
    tonumber = true }

-- The standard library tables. Their own members, functions and constants, are never game
-- values; any other field of them is scanned like any field.
local LIBRARY = { math = true, string = true, table = true, bit = true, coroutine = true, os = true, io = true,
    debug = true }
local MEMBERS = {}
for lib in pairs(LIBRARY) do
    MEMBERS[lib] = {}
    for k, v in pairs(rawget(_G, lib) or {}) do
        if type(k) == "string" and (type(v) == "function" or type(v) == "number") then MEMBERS[lib][k] = true end
    end
end

local UNSAFE = { rawset = true, getfenv = true, setfenv = true, setmetatable = true, getmetatable = true }

local function unwrap(e)
    while e.k == "Paren" do e = e.e end
    return e
end

-- An index's key as a value: the field name, a literal string or integer key, or nil. A
-- number literal that is not an integer counts as a computed key.
local function fieldOf(e)
    if not e.bracket then return e.field end
    local k = unwrap(e.key)
    if k.k == "String" then return A.value(k) end
    if k.k == "Number" then
        local v = A.value(k)
        if v and v % 1 == 0 then return v end
    end
end

-- A key component: identifiers as they are, other strings escaped, integers marked and
-- written out in full, so two keys match only when Lua would find the same slot.
local function enc(f)
    if type(f) == "number" then return "#" .. string.format("%.0f", f) end
    if f:match("^[%a_][%w_]*$") then return f end
    return (f:gsub("[%%.#]", function(c) return string.format("%%%02X", c:byte()) end))
end

-- == States ==
--
-- p: keys known plain. t: stored tests, sid -> { key, when }, where the key is plain while
-- the local is when.

local function new() return { p = {}, t = {} } end

local function copy(S)
    local c = new()
    for k in pairs(S.p) do c.p[k] = true end
    for k, v in pairs(S.t) do c.t[k] = v end
    return c
end

local function meet(a, b)
    if not a then return b end
    if not b then return a end
    local c = new()
    for k in pairs(a.p) do if b.p[k] then c.p[k] = true end end
    for k, v in pairs(a.t) do
        local w = b.t[k]
        if w and w.key == v.key and w.when == v.when then c.t[k] = v end
    end
    return c
end

local function add(S, key)
    local c = copy(S)
    c.p[key] = true
    return c
end

-- A copy of S without the facts whose key (or a stored test's sid or key) matches.
local function without(S, match)
    local c = new()
    for k in pairs(S.p) do if not match(k) then c.p[k] = true end end
    for k, v in pairs(S.t) do
        if not match(k) and not match(v.key) then c.t[k] = v end
    end
    return c
end

local function under(key)
    local prefix = key .. "."
    return function(k) return k == key or k:sub(1, #prefix) == prefix end
end

local function hasField(f)
    local mid, tail = "." .. f .. ".", "." .. f
    return function(k) return k:find(mid, 1, true) ~= nil or k:sub(-#tail) == tail end
end

local function isChain(k) return k:find(".", 1, true) ~= nil end

-- == The scanner ==

local function secretUses(src, names)
    local chunk, err = A.parse(src)
    if not chunk then return { "parse error: " .. err } end
    local named, wild, calls = {}, {}, {}
    for _, n in ipairs(names) do
        local w = n:match("^([%w_]+)%.%*$")
        local c = n:match("^([%w_]+%*?)%(%)$")
        if w then wild[w] = true
        elseif c then calls[#calls + 1] = c
        else named[n] = true end
    end
    local lines = {}
    for l in (src .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = l end
    local bad = {}
    local freeTracked, volatile = {}, {}

    -- Every node under n, statements and expressions, nested functions included.
    local SKIP = { decl = true, decls = true, vars = true, var = true, params = true, parent = true, within = true }
    local function visit(n, f)
        if type(n) ~= "table" then return end
        if n.k then f(n) end
        for key, child in pairs(n) do
            if not SKIP[key] and type(child) == "table" then visit(child, f) end
        end
    end

    local function key(e)
        e = unwrap(e)
        if e.k == "Name" then return e.decl and ("#" .. e.decl.id) or ("@" .. e.name) end
        if e.k == "Index" then
            local f = fieldOf(e)
            local o = f ~= nil and key(e.obj)
            return o and (o .. "." .. enc(f)) or nil
        end
    end

    -- A key where every computed index stands for any element: auras[i] and auras[j] both
    -- give one shape.
    local function shape(e)
        e = unwrap(e)
        if e.k == "Name" then return key(e) end
        if e.k == "Index" then
            local o = shape(e.obj)
            if not o then return nil end
            local f = fieldOf(e)
            return o .. "." .. (f ~= nil and enc(f) or "#?")
        end
    end

    -- The callee's last name: f in f(), a.b.f(), a:f().
    local function calleeName(e)
        if e.k == "Method" then return e.name end
        local f = unwrap(e.fn)
        if f.k == "Name" then return f.name end
        if f.k == "Index" then
            local v = fieldOf(f)
            return type(v) == "string" and v or nil
        end
    end

    local function source(e)
        local n = calleeName(e)
        if not n then return false end
        for _, c in ipairs(calls) do
            if c:sub(-1) == "*" then
                if n:sub(1, #c - 1) == c:sub(1, -2) then return true end
            elseif n == c then
                return true
            end
        end
        return false
    end

    local function tracked(e)
        e = unwrap(e)
        if e.k == "Name" then
            if e.decl then return e.decl.tracked == true end
            return freeTracked[e.name] == true
        end
        if e.k == "Index" then
            local o, f = unwrap(e.obj), fieldOf(e)
            if o.k == "Name" and not o.decl and LIBRARY[o.name] and type(f) == "string" and MEMBERS[o.name][f] then
                return false
            end
            if o.k == "Name" and wild[o.name] then return true end
            return type(f) == "string" and named[f] == true
        end
        if e.k == "Call" or e.k == "Method" then return source(e) end
        return false
    end

    -- Whether e's value can be a tracked value whole.
    local function carries(e)
        e = unwrap(e)
        if e.k == "Binop" and (e.op == "and" or e.op == "or") then return carries(e.a) or carries(e.b) end
        return tracked(e)
    end

    -- The expression whose value the i-th name of a list takes: its own, or the last one where
    -- that is a call, whose later results fill the names past the list.
    local function sourceOf(exprs, i)
        if exprs[i] then return exprs[i] end
        local last = exprs[#exprs]
        if last and (last.k == "Call" or last.k == "Method") then return last end
    end

    -- Bindings named in names, aliases (to a fixpoint) and bindings a nested function assigns.
    local pairsOf = {}
    visit(chunk, function(n)
        if n.k == "Local" then
            for i, d in ipairs(n.decls) do
                if named[d.name] then d.tracked, d.named = true, true end
                local e = sourceOf(n.exprs, i)
                if e then pairsOf[#pairsOf + 1] = { d, e } end
            end
        elseif n.k == "Assign" then
            for i, t in ipairs(n.targets) do
                if t.k == "Name" then
                    if t.decl and t.within ~= t.decl.within then volatile["#" .. t.decl.id] = true end
                    local e = sourceOf(n.exprs, i)
                    if e then pairsOf[#pairsOf + 1] = { t.decl or t.name, e } end
                end
            end
        elseif n.k == "Function" then
            for _, d in ipairs(n.params) do if named[d.name] then d.tracked, d.named = true, true end end
        elseif n.k == "NumFor" then
            if named[n.var.name] then n.var.tracked, n.var.named = true, true end
        elseif n.k == "GenFor" then
            for _, d in ipairs(n.vars) do if named[d.name] then d.tracked, d.named = true, true end end
        elseif n.k == "LocalFunction" then
            if named[n.decl.name] then n.decl.tracked, n.decl.named = true, true end
        elseif n.k == "Name" and not n.decl and named[n.name] then
            freeTracked[n.name] = true
        end
    end)
    local changed = true
    while changed do
        changed = false
        for _, pr in ipairs(pairsOf) do
            local t = pr[1]
            local was = type(t) == "table" and t.tracked or freeTracked[t]
            if not was and carries(pr[2]) then
                if type(t) == "table" then t.tracked = true else freeTracked[t] = true end
                changed = true
            end
        end
    end

    local function unstable(k)
        return isChain(k) or k:sub(1, 1) == "@" or volatile[k] == true
    end

    local function text(e)
        if e.k == "Name" then return e.name end
        if e.k == "Paren" then return text(e.e) end
        if e.k == "Index" then
            local f = fieldOf(e)
            if type(f) == "string" and f:match("^[%a_][%w_]*$") then return text(e.obj) .. "." .. f end
            return text(e.obj) .. "[]"
        end
        if e.k == "Call" then return text(e.fn) .. "()" end
        if e.k == "Method" then return text(e.obj) .. ":" .. e.name .. "()" end
        return "?"
    end

    local function lineOf(n) return ((lines[n.line] or ""):gsub("^%s+", "")) end

    local function report(e)
        bad[#bad + 1] = text(e) .. ": " .. lineOf(e)
    end

    -- == Cannot verify ==

    -- Once per node and construct, so two identical lines give two reports.
    local seen = {}
    local function cannot(n, what, id)
        id = id or n
        seen[id] = seen[id] or {}
        if not seen[id][what] then
            seen[id][what] = true
            bad[#bad + 1] = "cannot verify " .. what .. ": " .. lineOf(n)
        end
    end

    -- Tables whose tracked field the code names, by shape.
    local withTracked = {}
    visit(chunk, function(n)
        if n.k == "Index" and tracked(n) then
            local o = shape(n.obj)
            if o then withTracked[o] = true end
        elseif n.k == "Method" and named[n.name] then
            local o = shape(n.obj)
            if o then withTracked[o] = true end
        end
    end)

    local function declared(d, line)
        if PURE[d.name] then cannot({ line = line }, "rebinding " .. d.name, d) end
    end

    local function libraryRoot(e)
        e = unwrap(e)
        while e.k == "Index" do e = unwrap(e.obj) end
        return e.k == "Name" and not e.decl and LIBRARY[e.name] == true
    end

    local lookups = {}
    visit(chunk, function(n)
        local k = n.k
        if k == "Call" then
            local f, a1, a2 = unwrap(n.fn), n.args[1] and unwrap(n.args[1]), n.args[2] and unwrap(n.args[2])
            if f.k == "Name" and not f.decl and f.name == "rawget" and #n.args == 2 and a1.k == "Name" and not a1.decl
                and a1.name == "_G" and a2.k == "String" then
                local s = A.value(a2)
                if type(s) == "string" and not named[s] and not wild[s] then lookups[f], lookups[a1] = true, true end
            end
        elseif k == "Name" and not n.decl and not lookups[n] then
            if n.name == "_G" or n.name == "rawget" or UNSAFE[n.name] then cannot(n, n.name) end
        elseif k == "Index" and n.bracket and fieldOf(n) == nil then
            local o = unwrap(n.obj)
            local ok = o.k == "Name" and wild[o.name]
            local ko = shape(n.obj)
            if ok or (ko and withTracked[ko]) then cannot(n, "computed index") end
        elseif k == "Assign" then
            for _, t in ipairs(n.targets) do
                if t.k == "Name" and not t.decl and PURE[t.name] then cannot(t, "rebinding " .. t.name) end
                if t.k == "Index" and libraryRoot(t.obj) then cannot(t, "library field") end
            end
        elseif k == "Local" then
            for _, d in ipairs(n.decls) do declared(d, n.line) end
        elseif k == "LocalFunction" then
            declared(n.decl, n.line)
        elseif k == "Function" then
            for _, d in ipairs(n.params) do declared(d, n.line) end
        elseif k == "NumFor" then
            declared(n.var, n.line)
        elseif k == "GenFor" then
            for _, d in ipairs(n.vars) do declared(d, n.line) end
        end
    end)

    -- == Reads ==

    local function pureCall(e)
        return e.k == "Call" and e.fn.k == "Name" and not e.fn.decl and PURE[e.fn.name] == true
    end

    -- The statement's call rule. LuaJIT may read an operand after a call later in the same
    -- statement (a local operand is read where the operator runs; an assignment's target table
    -- is read before its right-hand side). So while a statement holds a non-pure call that is
    -- not around the read, what a call could change is unknown, whatever the facts say.
    -- calls counts the statement's non-pure calls; around counts those being evaluated.
    local calls, around = 0, 0

    local function countCalls(n)
        if type(n) ~= "table" or n.k == "Function" then return 0 end
        local c = (n.k == "Method" or (n.k == "Call" and not pureCall(n))) and 1 or 0
        for key, child in pairs(n) do
            if not SKIP[key] and type(child) == "table" then c = c + countCalls(child) end
        end
        return c
    end

    -- Starts a statement whose expressions are the lists given.
    local function begin(...)
        calls, around = 0, 0
        for i = 1, select("#", ...) do
            local l = select(i, ...)
            if l then calls = calls + countCalls(l) end
        end
    end

    local function known(k, S)
        return k ~= nil and S.p[k] == true and not (calls > around and unstable(k))
    end

    local function checkUse(e, S)
        if e.k ~= "Paren" and tracked(e) and not known(key(e), S) then report(e) end
    end

    -- A whole test: secret(R) or plain(R), in any brackets. Returns R's key and when.
    local function wholeTest(e)
        e = unwrap(e)
        if e.k == "Call" and e.fn.k == "Name" and not e.fn.decl and #e.args == 1
            and (e.fn.name == "secret" or e.fn.name == "plain") then
            local k = key(e.args[1])
            if k then return k, e.fn.name == "plain" end
        end
    end

    local walkFunction

    -- eval(e, S, ctx) returns the states after e when it is truthy and when it is falsy,
    -- whether its value is known plain, and whether it carries no possibly secret value.
    -- ctx "use" means the value itself is read.
    local function eval(e, S, ctx)
        if ctx == "use" then checkUse(e, S) end
        local k = e.k
        if k == "Paren" then
            return eval(e.e, S, ctx)
        elseif k == "Name" then
            local sid = e.decl and S.t["#" .. e.decl.id]
            local tr = tracked(e)
            local pv = tr and known(key(e), S)
            local ap = pv or not tr
            if sid then
                if sid.when then return add(S, sid.key), S, pv, ap end
                return S, add(S, sid.key), pv, ap
            end
            return S, S, pv, ap
        elseif k == "Number" or k == "String" or k == "Const" then
            return S, S, true, true
        elseif k == "Vararg" then
            return S, S, false, true
        elseif k == "Function" then
            walkFunction(e)
            return S, S, true, true
        elseif k == "Table" then
            local s1 = S
            for _, it in ipairs(e.items) do
                if it.key then s1 = meet(eval(it.key, s1, "use")) end
                s1 = meet(eval(it.value, s1))
            end
            return s1, s1, true, true
        elseif k == "Index" then
            local s1 = meet(eval(e.obj, S, "use"))
            if e.bracket then s1 = meet(eval(e.key, s1, "use")) end
            local tr = tracked(e)
            local kk = key(e)
            local pv = tr and known(kk, s1)
            return s1, s1, pv, pv or not tr
        elseif k == "Call" then
            local tk, when = wholeTest(e)
            local impure = not pureCall(e)
            if impure then around = around + 1 end
            local s1 = meet(eval(e.fn, S, "use"))
            for _, a in ipairs(e.args) do s1 = meet(eval(a, s1)) end
            if impure then around = around - 1 end
            if tk then
                if when then return add(s1, tk), s1, true, true end
                return s1, add(s1, tk), true, true
            end
            if impure then s1 = without(s1, unstable) end
            return s1, s1, false, not tracked(e)
        elseif k == "Method" then
            around = around + 1
            local s1 = meet(eval(e.obj, S, "use"))
            checkUse({ k = "Index", obj = e.obj, field = e.name, line = e.line }, s1)
            for _, a in ipairs(e.args) do s1 = meet(eval(a, s1)) end
            around = around - 1
            s1 = without(s1, unstable)
            return s1, s1, false, not tracked(e)
        elseif k == "Unop" then
            local t, f = eval(e.a, S, "use")
            if e.op == "not" then return f, t, true, true end
            local s1 = meet(t, f)
            return s1, s1, true, true
        elseif k == "Binop" then
            if e.op == "and" then
                local at, af, pa, qa = eval(e.a, S, "use")
                local bt, bf, pb, qb = eval(e.b, at, ctx)
                return bt, meet(af, bf), pa and pb, qa and qb
            elseif e.op == "or" then
                local at, af, pa, qa = eval(e.a, S, "use")
                local bt, bf, pb, qb = eval(e.b, af, ctx)
                return meet(at, bt), bf, pa and pb, qa and qb
            end
            local s1 = meet(eval(e.a, S, "use"))
            s1 = meet(eval(e.b, s1, "use"))
            return s1, s1, true, true
        end
        error("unknown expression " .. tostring(k))
    end

    -- The state after e, and whether its value is plain for a target: strictly known plain
    -- for a named target, carrying no tracked value that is not known plain for any other.
    local function after(e, S, ctx)
        local t, f, pv, ap = eval(e, S, ctx)
        return meet(t, f), { pv, ap }
    end

    local function plainFor(target, pv)
        if not pv then return false end
        local strict
        if target.k == "Name" then
            if target.decl then strict = target.decl.named else strict = named[target.name] end
        else
            strict = tracked(target)
        end
        if strict then return pv[1] end
        return pv[2]
    end

    -- What a loop assigns or calls anywhere inside it: its facts die at the loop's head.
    local headCache = {}
    local function headKill(loop, S)
        local m = headCache[loop]
        if not m then
            local keys, fields, computed, calls = {}, {}, false, false
            visit(loop, function(n)
                if n.k == "Assign" then
                    for _, t in ipairs(n.targets) do
                        local f = t.k == "Index" and fieldOf(t)
                        if t.k == "Name" then keys[#keys + 1] = key(t)
                        elseif f ~= nil then fields[#fields + 1] = enc(f)
                        else computed = true end
                    end
                elseif n.k == "Local" then
                    for _, d in ipairs(n.decls) do keys[#keys + 1] = "#" .. d.id end
                elseif n.k == "LocalFunction" then
                    keys[#keys + 1] = "#" .. n.decl.id
                elseif n.k == "NumFor" then
                    keys[#keys + 1] = "#" .. n.var.id
                elseif n.k == "GenFor" then
                    for _, d in ipairs(n.vars) do keys[#keys + 1] = "#" .. d.id end
                    calls = true
                elseif n.k == "Method" or (n.k == "Call" and not pureCall(n)) then
                    calls = true
                end
            end)
            m = function(k)
                for _, x in ipairs(keys) do if under(x)(k) then return true end end
                for _, f in ipairs(fields) do if hasField(f)(k) then return true end end
                if computed and isChain(k) then return true end
                if calls and unstable(k) then return true end
                return false
            end
            headCache[loop] = m
        end
        return without(S, m)
    end

    local walkBlock

    local function stat(s, S, loop)
        local k = s.k
        if k == "Local" then
            begin(s.exprs)
            local s1, pvs = S, {}
            for i, e in ipairs(s.exprs) do s1, pvs[i] = after(e, s1) end
            local last = s.exprs[#s.exprs]
            local multi = last and (last.k == "Call" or last.k == "Method" or last.k == "Vararg")
            for i, d in ipairs(s.decls) do
                local dk = "#" .. d.id
                s1 = without(s1, under(dk))
                local e = s.exprs[i]
                if e then
                    local tk, when = wholeTest(e)
                    if tk and #s.exprs == 1 and not volatile[dk] then
                        s1 = copy(s1)
                        s1.t[dk] = { key = tk, when = when }
                    end
                    if plainFor({ k = "Name", decl = d }, pvs[i]) and not (calls > 0 and unstable(dk)) then
                        s1 = add(s1, dk)
                    end
                elseif not (multi and i > #s.exprs) then
                    s1 = add(s1, dk)
                end
            end
            return s1
        elseif k == "LocalFunction" then
            local dk = "#" .. s.decl.id
            walkFunction(s.func)
            return add(without(S, under(dk)), dk)
        elseif k == "Assign" then
            begin(s.targets, s.exprs)
            local s1, pvs = S, {}
            for _, t in ipairs(s.targets) do
                if t.k == "Index" then
                    s1 = after(t.obj, s1, "use")
                    s1 = after(t.key, s1, "use")
                end
            end
            for i, e in ipairs(s.exprs) do s1, pvs[i] = after(e, s1) end
            for _, t in ipairs(s.targets) do
                local f = t.k == "Index" and fieldOf(t)
                if t.k == "Name" then s1 = without(s1, under(key(t)))
                elseif f ~= nil then s1 = without(s1, hasField(enc(f)))
                else s1 = without(s1, isChain) end
            end

            -- The order a multiple assignment writes in is not defined, so none of its
            -- targets is known after it. A target a call in the statement could change is
            -- not known either: the table it names may not be the one written.

            if #s.targets == 1 then
                local t = s.targets[1]
                local tk = key(t)
                if tk and plainFor(t, pvs[1]) and not (calls > 0 and unstable(tk)) then s1 = add(s1, tk) end
            end
            return s1
        elseif k == "CallStat" then
            begin(s.call)
            return (after(s.call, S))
        elseif k == "Do" then
            return walkBlock(s.body, S, loop)
        elseif k == "While" then
            local h = headKill(s, S)
            begin(s.cond)
            local t, f = eval(s.cond, h, "use")
            local lp = { breaks = {} }
            walkBlock(s.body, t, lp)
            local out = f
            for _, b in ipairs(lp.breaks) do out = meet(out, b) end
            return out
        elseif k == "Repeat" then
            local h = headKill(s, S)
            local lp = { breaks = {} }
            local e = walkBlock(s.body, h, lp)
            begin(s.cond)
            local t = eval(s.cond, e or new(), "use")
            local out = e and t or nil
            for _, b in ipairs(lp.breaks) do out = meet(out, b) end
            return out
        elseif k == "NumFor" then
            begin(s.start, s.stop, s.step)
            local s1 = after(s.start, S, "use")
            s1 = after(s.stop, s1, "use")
            if s.step then s1 = after(s.step, s1, "use") end
            local h = headKill(s, s1)
            local lp = { breaks = {} }
            walkBlock(s.body, h, lp)
            local out = h
            for _, b in ipairs(lp.breaks) do out = meet(out, b) end
            return out
        elseif k == "GenFor" then

            -- The iterator is called at the head before every pass and once more at the end.

            begin(s.exprs)
            local s1 = S
            for i, e in ipairs(s.exprs) do s1 = after(e, s1, i == 1 and "use" or nil) end
            local h = headKill(s, without(s1, unstable))
            local lp = { breaks = {} }
            walkBlock(s.body, h, lp)
            local out = h
            for _, b in ipairs(lp.breaks) do out = meet(out, b) end
            return out
        elseif k == "If" then
            local cur, out, any = S, nil, false
            for _, c in ipairs(s.clauses) do
                begin(c.cond)
                local t, f = eval(c.cond, cur, "use")
                local e = walkBlock(c.body, t, loop)
                if e then out, any = meet(out, e), true end
                cur = f
            end
            local e = cur
            if s.orelse then e = walkBlock(s.orelse, cur, loop) end
            if e then out, any = meet(out, e), true end
            return any and out or nil
        elseif k == "Return" then
            begin(s.exprs)
            local s1 = S
            for _, e in ipairs(s.exprs) do s1 = after(e, s1) end
            return nil
        elseif k == "Break" then
            if loop then loop.breaks[#loop.breaks + 1] = S end
            return nil
        elseif k == "Goto" then
            return nil
        end
        error("unknown statement " .. tostring(k))
    end

    -- A block's end state, or nil where every path through it exits. A label starts with
    -- nothing known; code after an exit is still read, from nothing known.
    walkBlock = function(b, S, loop)
        local cur = S
        for _, s in ipairs(b) do
            if s.k == "Label" then
                cur = new()
            else
                local res = stat(s, cur or new(), loop)
                if cur then cur = res end
            end
        end
        return cur
    end

    -- A function starts with nothing known, its parameters included.
    walkFunction = function(f)
        local c, a = calls, around
        walkBlock(f.body, new(), nil)
        calls, around = c, a
    end

    walkFunction(chunk)
    return bad
end

return secretUses
