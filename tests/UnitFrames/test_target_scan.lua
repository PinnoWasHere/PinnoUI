local secretUses = require("secret_uses")
local allow = require("secret_allow")
local S = require("secret_scan")

-- The shared source scanner (secret_uses.lua) and the Target's unit reads (docs/tasks/
-- p1-target.yaml, docs/tasks/secret-scanner-model.yaml): a guard counts only where every path
-- into the use is guarded, every read the Target adds tests for a secret before any
-- comparison, index, truth test or arithmetic, and each form a review found past the scanner
-- is reported. The generated cases are in test_secret_generated.lua.

T.test("target scan: an or-guard counts only where it opens its and-term (negative controls)", function()
    local UNSAFE = {
        "if ok and not plain(v) or v > 0 then return end",
        "if ok and secret(v) or v > 0 then return end",
        "local a = ok and secret(v) or v + 1",
        "if x and y and secret(v) or v == 2 then f() end",
        "if (ok and secret(v)) or v > 0 then return end",
        "return ok and not plain(v) or v * 2",
        "if false == secret(v) or v > 0 then return end",
        "if secret(v) == false or v > 0 then return end",
        "if true ~= secret(v) or v > 0 then return end",
        "if not not plain(v) or v > 0 then return end",
        "if x == not plain(v) or v > 0 then return end",
        "if f(secret(v)) or v > 0 then return end",
        "if g(f(secret(v))) or v > 0 then return end",
        "if not f(plain(v)) or v > 0 then return end",
        "if x .. secret(v) or v > 0 then return end",
        "local s = secret(v)\nif false == s or v > 0 then return end",
        "local s = secret(v)\nif not s or v > 0 then return end",
        "if not not secret(v) and v > 0 then return end",
        "if false == plain(v) and v > 0 then return end",
        "if x ~= not secret(v) and v > 0 then return end",
        "if f(not secret(v)) and v > 0 then return end",
        "if f(plain(v)) and v > 0 then return end",
        "local a = false == secret(v) or v + 1",
        "local a = (x == secret(v)) or v + 1",
    }
    local SAFE = {
        "if not plain(v) or v > 0 then return end",
        "if secret(v) or v > 0 then return end",
        "if ok or secret(v) or v > 0 then return end",
        "local a = ok or not plain(v) or v > 1",
        "return secret(v) or v * 2",
        "local a = f(ok and 1, secret(v) or v > 1)",
        "if ok and (secret(v) or v > 0) then return end",
        "if ok and not secret(v) and v > 0 then return end",
        "if (secret(v)) or v > 0 then return end",
        "if ((not plain(v))) or v > 0 then return end",
        "if (not secret(v)) and v > 0 then return end",
        "if ok or (plain(v)) and v > 0 then return end",
        "if ok or not secret(v) and v > 0 then return end",
        "local s = secret(v)\nif s or v > 0 then return end",
        "local a = f(x, (secret(v)) or v > 1)",
    }
    local missed, wrong = {}, {}
    for _, src in ipairs(UNSAFE) do
        if #secretUses(src, { "v" }) == 0 then missed[#missed + 1] = src end
    end
    for _, src in ipairs(SAFE) do
        local bad = secretUses(src, { "v" })
        if #bad > 0 then wrong[#wrong + 1] = src .. " -> " .. table.concat(bad, "; ") end
    end
    T.eq(table.concat(missed, "\n"), "", "unsafe forms the scan missed")
    T.eq(table.concat(wrong, "\n"), "", "safe forms the scan reported")
end)

T.test("target scan: round two's forms (a continued initialiser, a bracketed read, a reassigned test)", function()
    local UNSAFE = {
        "local s = secret(v)\nand ok\nif s or v > 0 then return end",
        "if ok and not plain(v) or (v) > 0 then return end",
        "local s = secret(v)\ns = false\nif s or v > 0 then return end",
    }
    local missed = {}
    for _, src in ipairs(UNSAFE) do
        if #secretUses(src, { "v" }) == 0 then missed[#missed + 1] = src:gsub("\n", " | ") end
    end
    T.eq(table.concat(missed, "\n"), "", "unsafe forms the scan missed")
end)

T.test("target scan: round three's forms (shadowing, an indexed destination, loops, closures, goto, until)", function()
    local UNSAFE = {
        "local s=secret(v); local function f(v) return s or v>0 end; return f(x)",
        "local s=secret(v); s,t[1]=false,1; return s or v>0",
        "if secret(v) then return end; while v>0 do v=x end",
        "if secret(v) then return end; local function f() return v>0 end; v=x; return f()",
        "goto l; if secret(v) then return end; ::l:: return v>0",
        "repeat until (v)",
    }
    local missed = {}
    for _, src in ipairs(UNSAFE) do
        if #secretUses(src, { "v", "x" }) == 0 then missed[#missed + 1] = src end
    end
    T.eq(table.concat(missed, "\n"), "", "unsafe forms the scan missed")
end)

T.test("target scan: review round one of the scanner (each form reported, by a fix or as cannot verify)", function()
    local V = { "v", "z", "x" }
    local CASES = {

        -- 1. Conflicting targets in one multiple assignment: no target is known after it.

        { "local v=1; v,v=z,1; return v+1", V, "v: " },
        { "local u=t; u.x,t.x=z,1; return t.x+1", V, "t.x: " },
        { "t.x,t=1,other; return t.x+1", V, "t.x: " },

        -- 2. A stored test is trusted only as its statement's only initialiser.

        { "local v=1; local function g()v=z end; local s,_=secret(v),pcall(g); return s or v+1", V, "v: " },
        { "local v=1; local function g()v=z end; local s,_=secret(v),g(); return s or v+1", V, "v: " },

        -- 3. A generic for calls its iterator at the head, even when the body never runs.

        { "local v=1; local function g()v=z end; for _ in g do end; return v+1", V, "v: " },
        { "t.x=1; local function g() t.x=z end; for _ in g do end; return t.x+1", V, "t.x: " },

        -- 4 and 5. The parser: a table argument ends its call; a carriage return ends a comment.

        { "local f=function()return false end; local a=f{} or v; return a+1", V, "a: " },
        { "-- hi\rreturn v+1", V, "v: " },

        -- 6. A literal key is that exact field: "a.x" is not the path a.x; "\120" is x.

        { 't["a.x"]=1; return t.a.x+1', V, "t.a.x: " },
        { 'if plain(t.x) then t["\\120"]=z; return t.x+1 end', V, "t.x: " },

        -- 7. A bracketed or long literal key reads its field; a computed key on a table with
        -- tracked fields cannot be verified.

        { 'return t[("v")]+1', { "v", "z", "x", "t.*" }, "t.v: " },
        { "return t[ [=[v]=] ]+1", { "v", "z", "x", "t.*" }, "t.v: " },
        { 'local k="v"; return t[k]+1', { "v", "z", "x", "t.*" }, "cannot verify computed index: " },

        -- 8. A method call reads its method's field.

        { "return t:v()", V, "t.v: " },

        -- 9 and 10. _G and metatables cannot be verified.

        { "v=1; _G.v=z; return v+1", V, "cannot verify _G: " },
        { "local v=1; local u=setmetatable({},{__newindex=function()v=z end}); "
            .. "if not secret(u) and plain(v) then u.q=1; return v+1 end", { "v", "z", "x", "u" },
            "cannot verify setmetatable: " },

        -- The relaxations: a library table's own members only; a parameter starts unknown.

        { "return math.x+1", V, "math.x: " },
        { "local function g(a) local b=a+1; a=v; return b end; return g(v)", V, "a: " },

        -- A trusted name rebound, and a library table written.

        { "local v=1; type=function()v=z end; type(1); return v+1", V, "cannot verify rebinding type: " },
        { "local type=function()v=z end; return v", V, "cannot verify rebinding type: " },
        { "math.x = z; return 1", V, "cannot verify library field: " },
    }
    local missed = {}
    for i, c in ipairs(CASES) do
        local found = false
        for _, r in ipairs(secretUses(c[1], c[2])) do
            if r:sub(1, #c[3]) == c[3] then found = true end
        end
        if not found then
            missed[#missed + 1] = i .. " " .. c[1]:gsub("\r", "\\r") .. " -> " .. table.concat(secretUses(c[1], c[2]), "; ")
        end
    end
    T.eq(table.concat(missed, "\n"), "", "forms the scan missed or reported for another reason")
end)

-- Each case { source, names, the report it must give }.
local function missedOf(cases)
    local missed = {}
    for i, c in ipairs(cases) do
        local found = false
        local got = secretUses(c[1], c[2])
        for _, r in ipairs(got) do
            if r:sub(1, #c[3]) == c[3] then found = true end
        end
        if not found then missed[#missed + 1] = i .. " " .. c[1]:gsub("\n", " | ") .. " -> " .. table.concat(got, "; ") end
    end
    return table.concat(missed, "\n")
end

T.test("target scan: every name bound from a tracked call's results is tracked", function()
    local U = { "Unit*()" }
    T.eq(missedOf({
        { 'local _, off = UnitAttackSpeed("player")\nreturn off + 1', U, "off: " },
        { 'local a, b, c = 1, UnitStat("player")\nreturn c + 1', U, "c: " },
        { 'local p, q\np, q = UnitAttackSpeed("player")\nreturn q + 1', U, "q: " },
    }), "", "later results the scan missed")
end)

T.test("target scan: a call in a statement makes what it could change unknown for the whole statement", function()
    T.eq(missedOf({
        { "local function refresh() v = z return 2 end\nif secret(v) then return end\nreturn v + refresh()",
            { "v", "z" }, "v: " },
        { "local function refresh() v = z return 2 end\nif secret(v) then return end\nreturn v > refresh()",
            { "v", "z" }, "v: " },
        { "local function refresh() state.row = nextRow return 2 end\nstate.row.v = refresh() + 1\n"
            .. "return state.row.v + 1", { "v" }, "state.row.v: " },
    }), "", "reads after a call in the same statement the scan missed")
end)

T.test("target scan: a computed index on an element whose fields are tracked cannot be verified", function()
    T.eq(missedOf({
        { 'local k = "duration"\nfor i = 1, #auras do\nlocal d = auras[i].duration\nif secret(d) then d = 0 end\n'
            .. "return d + auras[i][k]\nend", { "duration" }, "cannot verify computed index: " },
        { "local d = auras[i].duration\nreturn auras[j][k]", { "duration" }, "cannot verify computed index: " },
    }), "", "computed indexes the scan missed")
end)

T.test("target scan: numeric keys compare as numbers, and a key that is not an integer cannot be verified", function()
    T.eq(missedOf({
        { "if secret(t[1]) then return end\nreturn t[1.000000000000001] + 1", { "t.*" }, "cannot verify computed index: " },
        { "if secret(t[1]) then return end\nreturn t[2] + 1", { "t.*" }, "t[]: " },
    }), "", "numeric keys the scan confused")
    T.eq(table.concat(secretUses("if secret(t[1]) then return end\nreturn t[1.0] + t[1] + 1", { "t.*" }), "; "), "",
        "1.0 and 1 are one key")
end)

-- A scan's raw reports for an in-memory variant of its function: line after gets extra after it.
local function variant(group, file, header, after, extra)
    for _, s in ipairs(S.SCANS) do
        if s[1] == group and s[2] == file and s[3] == header then
            local src = S.body(file, header)
            local i = src:find(after, 1, true)
            assert(i, "no line " .. after)
            local e = src:find("\n", i, true) or #src
            return S.scan(group, file, header, s[4], src:sub(1, e) .. extra .. "\n" .. src:sub(e + 1))
        end
    end
    error("no scan " .. header)
end

T.test("target scan: the renames match whole identifiers and field paths", function()
    local function has(list, s)
        for _, r in ipairs(list) do if r:find(s, 1, true) then return true end end
        return false
    end
    local got = variant("threat", "Meter/Threat.lua", "function Threat.Draw(", "function Threat.Draw(",
        "    local q = player.name:lower()")
    T.truthy(has(got, "player.name: local q = player.name:lower()"), "player.name in Threat.Draw: " .. table.concat(got, "; "))
    got = variant("target", "UnitFrames/Player.lua", "    function I.RangePaint(frame, m)", "function I.RangePaint(frame, m)",
        "        local q = other.v + 1")
    T.truthy(has(got, "other.v: local q = other.v + 1"), "other.v in I.RangePaint: " .. table.concat(got, "; "))
end)

T.test("target scan: an allow entry clears only the occurrences it declares", function()
    local got = variant("target", "UnitFrames/Player.lua", "    local function waited(frame, m)", "frame:SetAlpha(m)",
        "        if m < hi then\n        end")
    T.eq(table.concat(got, "; "), "m: if m < hi then", "the second identical read is reported")
end)

T.test("target scan: every allow entry names a read its function still holds", function()
    local stale = {}
    for _, e in ipairs(allow.entries) do
        local text = e.read:match("^[^:]+: (.*)$") or ""
        local held = false
        for _, s in ipairs(S.SCANS) do
            if s[2] == e.file and s[3] == e.fn then
                local n = 0
                for _, r in ipairs(S.raw(s[1], s[2], s[3], s[4])) do if r == e.read then n = n + 1 end end
                if n == (e.count or 1) then held = true end
            end
        end
        if not held or not S.body(e.file, e.fn):find(text, 1, true) or not e.reason or #e.reason < 10 then
            stale[#stale + 1] = e.file .. " " .. e.fn .. ": " .. e.read
        end
    end
    T.eq(table.concat(stale, "\n"), "", "allow entries whose read no scan reports exactly as often as declared")
end)

T.test("target scan: every unit read the Target adds tests for a secret first", function()
    T.eq(table.concat(S.run("target"), "\n"), "", "every maybe-secret value tested first or handed on whole")
end)
