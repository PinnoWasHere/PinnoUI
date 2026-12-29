-- Which product functions read game values, found from the source (test_secret_coverage).
-- require("secret_reach") returns { apis, readers }.
--
-- apis(): the game functions the product reaches, derived from its source: every free name
-- starting Unit, C_ or Get followed by a capital, and every literal name the product hands
-- to its game helpers (game, gameFlag, plainFlag) or looks up with rawget(_G, "...").
--
-- readers(file, apis): the functions of file that read a game value, each
-- { fn = node, why = text }. A function reads one when its own code (nested functions apart)
-- names an API from apis, as a free name, a literal or a local holding a looked-up API, or
-- when it reads an event's payload: an OnEvent script with a parameter past the event's name,
-- or a function such a script hands its payload on to (S.OnEvent(e, ...)).

local S = require("secret_scan")
local A = require("lua_ast")

local SKIP = { decl = true, decls = true, vars = true, var = true, params = true, parent = true, within = true }

-- Every node under n, not descending into nested functions when own is set. A dotted field's
-- name (a.UnitName) is no literal.
local function visit(n, f, own, top)
    if type(n) ~= "table" then return end
    if n.k == "Function" and own and n ~= top then return end
    if n.k then f(n) end
    for key, child in pairs(n) do
        if not SKIP[key] and type(child) == "table" and not (n.k == "Index" and not n.bracket and key == "key") then
            visit(child, f, own, top)
        end
    end
end

local HELPERS = { game = true, gameFlag = true, plainFlag = true }

local function apiName(s) return type(s) == "string" and (s:match("^Unit%u") or s:match("^C_%u") or s:match("^Get%u")) ~= nil end

local function unwrap(e)
    while e.k == "Paren" do e = e.e end
    return e
end

-- The literal a rawget(_G, "...") call looks up, or nil.
local function lookup(e)
    e = unwrap(e)
    if e.k ~= "Call" or #e.args ~= 2 then return nil end
    local f, a1, a2 = unwrap(e.fn), unwrap(e.args[1]), unwrap(e.args[2])
    if f.k == "Name" and not f.decl and f.name == "rawget" and a1.k == "Name" and a1.name == "_G" and a2.k == "String" then
        return A.value(a2)
    end
end

local function apis()
    local set = {}
    for _, file in ipairs(S.productFiles()) do
        visit(S.file(file).chunk, function(n)
            if n.k == "Name" and not n.decl and apiName(n.name) then set[n.name] = true end
            if n.k == "Call" then
                local f = unwrap(n.fn)
                local name = f.k == "Name" and f.name
                local a1 = n.args[1] and unwrap(n.args[1])
                if HELPERS[name] and a1 and a1.k == "String" then set[A.value(a1)] = true end
                local l = lookup(n)
                if apiName(l) then set[l] = true end
            end
        end)
    end
    return set
end

-- The text of a callee: a name or a dotted chain, or nil.
local function chain(e)
    e = unwrap(e)
    if e.k == "Name" then return e.name end
    if e.k == "Index" and not e.bracket then
        local o = chain(e.obj)
        return o and (o .. "." .. e.field) or nil
    end
end

local function readers(file, set)
    local p = S.file(file)
    local out, why = {}, {}
    local function mark(fn, w)
        if not why[fn] then
            why[fn] = w
            out[#out + 1] = { fn = fn, why = w }
        end
    end

    -- Locals that hold a looked-up API (local S = rawget(_G, "C_Spell")).
    local holds = {}
    visit(p.chunk, function(n)
        if n.k == "Local" then
            for i, d in ipairs(n.decls) do
                local e = n.exprs[i] and unwrap(n.exprs[i])
                if e and ((e.k == "Name" and not e.decl and set[e.name]) or set[lookup(e) or false]) then
                    holds[d] = true
                end
            end
        end
    end)

    for _, fn in ipairs(p.fns) do
        visit(fn.body, function(n)
            if n.k == "Name" and not n.decl and set[n.name] then mark(fn, "names " .. n.name)
            elseif n.k == "Name" and n.decl and holds[n.decl] then mark(fn, "uses " .. n.name .. ", a looked-up API")
            elseif n.k == "String" and set[A.value(n) or false] then mark(fn, "names \"" .. A.value(n) .. "\"") end
        end, true, fn)
    end

    -- Functions defined by name in this file, for the payload's hand-on.
    local byName = {}
    visit(p.chunk, function(n)
        if n.k == "LocalFunction" then byName[n.decl] = n.func end
        if n.k == "Assign" and #n.targets == 1 and n.exprs[1] and n.exprs[1].k == "Function" then
            local c = chain(n.targets[1])
            if c then byName[c] = n.exprs[1] end
        end
    end)
    local function resolve(e)
        e = unwrap(e)
        if e.k == "Function" then return e end
        if e.k == "Name" and e.decl then return byName[e.decl] end
        local c = chain(e)
        return c and byName[c] or nil
    end

    -- OnEvent scripts with a payload, and the functions they hand it to.
    visit(p.chunk, function(n)
        if n.k == "Method" and n.name == "SetScript" and #n.args == 2 then
            local a1 = unwrap(n.args[1])
            if a1.k == "String" and A.value(a1) == "OnEvent" then
                local h = resolve(n.args[2])
                if h and (#h.params > 2 or h.vararg) then
                    mark(h, "an OnEvent script with a payload")
                    if h.vararg then
                        visit(h.body, function(c)
                            if c.k == "Call" then
                                for _, a in ipairs(c.args) do
                                    if a.k == "Vararg" then
                                        local g = resolve(c.fn)
                                        if g then mark(g, "handed an event's payload") end
                                    end
                                end
                            end
                        end, true, h)
                    end
                end
            end
        end
    end)
    return out
end

return { apis = apis, readers = readers }
