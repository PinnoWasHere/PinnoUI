local stub = require("stub")

-- Style.lua's tokens, color resolution and text roles against tests/data/style_snapshot.lua.
-- The snapshot holds every value and resolved color the rest of the addon reads, as built
-- before boundary S1 moved them into Style.lua. A change here is a deliberate look change.

local function load()
    local _, ns = stub.LoadPlugin({ module = true })
    return ns
end

-- The module the snapshot reads. The snapshot was taken from Look.lua and Color.lua under
-- the same names, with Color.PORCELAIN read as PORCELAIN_TIMING.
local function source(ns) return ns.Style end

local function ser(v)
    local t = type(v)
    if t == "number" then
        if v == math.floor(v) and math.abs(v) < 2 ^ 53 then return ("%d"):format(v) end
        return ("%.17g"):format(v)
    elseif t == "string" then return ("%q"):format(v)
    elseif t == "table" then
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b)
            if type(a) == type(b) then return a < b end
            return type(a) == "number"
        end)
        local out = {}
        for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. ser(v[k]) end
        return "{" .. table.concat(out, ",") .. "}"
    end
    return tostring(v)
end

local function pack(...) return { n = select("#", ...), ... } end

local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE",
    "WARLOCK", "MONK", "DRUID", "DEMONHUNTER", "EVOKER", "BOGUS" }

-- name -> serialized value: every token, then each resolver's output on fixed inputs.
local function snapshot(ns)
    local S, out, fns = source(ns), {}, {}
    for k, v in pairs(S) do
        if type(v) == "function" then fns[#fns + 1] = k else out["token." .. k] = ser(v) end
    end
    table.sort(fns)
    local function call(label, f, ...)
        local ok, r = pcall(function(...) return pack(S[f](...)) end, ...)
        out["call." .. f .. "(" .. label .. ")"] = ok and ser(r) or "error"
    end
    local red, mid = { 1, 0, 0 }, { 0.2, 0.5, 0.9 }

    call("accent", "Color", "accent")
    call("class", "Color", "class")
    call("class,player", "Color", "class", "player")
    call("other", "Color", "other")
    for _, c in ipairs(CLASSES) do
        call(c, "ClassColor", c)
        call(c, "ClassTextColor", c)
    end
    call("nil", "ClassColor", nil)
    for _, n in ipairs({ "VALUE", "TEXT", "LABEL", "OFF", "GOOD", "WARN", "BAD", "NOPE" }) do call(n, "Ink", n) end
    call("mid,rest", "StepColor", mid, false)
    call("mid,hover", "StepColor", mid, true)
    call("nil", "PanelContext", nil, nil)
    call("extra,accent", "PanelContext", { x = red }, { 0, 1, 0 })
    for _, k in ipairs({ "nil", 0.18, 0.4, 0.6 }) do
        local arg = k ~= "nil" and k or nil
        call(tostring(k), "Separation", arg)
        call(tostring(k), "SeparationTints", arg)
    end
    call("", "WindowTints")
    call("red", "RowFill", red)
    call("mid", "RowFill", mid)
    for _, m in ipairs({ "Porcelain", "Flat", "SoftRelief" }) do
        call(m .. ",red", "MaterialFill", m, red)
        call(m .. ",mid", "MaterialFill", m, mid)
        call(m, "MaterialTrack", m)
        for _, s in ipairs({ "nil", 0, 0.4, 0.8, 1 }) do
            for _, o in ipairs({ "nil", 0, 0.5, 1 }) do
                call(("%s,%s,%s"):format(m, s, o), "TrackAlpha", m, s ~= "nil" and s or nil, o ~= "nil" and o or nil)
            end
        end
    end
    call("Click", "AccentText", "Click")
    call("health,MAGE", "ComponentColor", "health", nil, "MAGE")
    call("health,player", "ComponentColor", "health", "player")
    call("power", "ComponentColor", "power")
    call("other", "ComponentColor", "other")
    local item, pair = { tint = { a = "m.health" } }, { tint = { a = "m.health", b = "m.power", t = 0.3 } }
    local roles = { ["m.health"] = "health", ["m.power"] = "power" }
    call("cream", "JunctionColor", item, { mode = "cream" })
    call("neutral", "JunctionColor", item, { mode = "neutral" })
    call("nil", "JunctionColor", item, nil)
    call("owner", "JunctionColor", item, { mode = "owner", roles = roles })
    call("owner,own", "JunctionColor", item, { mode = "owner", colors = { ["m.health"] = red } })
    call("oklch", "JunctionColor", pair, { mode = "oklch", roles = roles })
    call("oklch,class", "JunctionColor", pair, { mode = "oklch", roles = roles, classes = { ["m.health"] = "DRUID" } })
    call("panel", "JunctionColor", { tint = { a = "body" } }, S.PanelContext(nil))
    for _, t in ipairs({ -1, 0, 0.1, 1 / 3, 0.5, 0.77, 1, 2 }) do
        call("stops," .. ser(t), "StopsAt", S.METER_COLORS.stops, t)
    end
    call("one", "StopsAt", { red }, 0.4)

    call("69ccf0", "Hex", "69ccf0")
    call("mid", "ToHex", mid)
    call("#69ccf0", "ParseHex", "#69ccf0")
    call("bad", "ParseHex", "bad")
    call("red,mid", "Mix", red, mid, 0.25)
    call("#69CCF0", "Bytes", "#69CCF0")
    call("bytes", "BytesHex", { 105, 204, 240 })
    call("blend", "Blend", { 9, 10, 11 }, { 188, 167, 236 }, 0.3)
    local mage, warm = { 105, 204, 240 }, { 200, 40, 40 }
    for _, src in ipairs({ { "mage", mage }, { "warm", warm } }) do
        for _, method in ipairs({ "C", "A" }) do
            call(src[1] .. "," .. method, "PorcelainMapped", src[2], method)
            call(src[1] .. "," .. method .. ",dark", "PorcelainStops", src[2], method, "dark")
            call(src[1] .. "," .. method .. ",quiet,30", "PorcelainStops", src[2], method, "quiet", 30)
        end
        call(src[1] .. ",quiet", "PorcelainBase", src[2], "quiet")
        call(src[1] .. ",dark", "PorcelainBase", src[2], "dark")
    end
    for _, u in ipairs({ 0, 0.1, 0.5, 0.82, 1 }) do
        for _, v in ipairs({ 0, 0.3, 1 }) do
            call(("%s,%s,fill"):format(u, v), "PorcelainTone", u, v, "fill")
            call(("%s,%s,back"):format(u, v), "PorcelainTone", u, v, "back")
        end
    end
    call("200,0.7,55", "PorcelainChannel", 200, 0.7, 55)
    call("22", "PorcelainSource", 22)
    call("default", "XPColors", mage, { 120, 80, 200 }, { 60, 200, 90 })
    call("50,split", "XPColors", mage, { 120, 80, 200 }, { 60, 200, 90 }, 50, "split")
    call("mid", "ToLch", 0.2, 0.5, 0.9)
    call("0.6,200", "MaxChroma", 0.6, 200)
    call("0.6,0.3,40", "Fit", 0.6, 0.3, 40)
    call("red,mid", "MixOk", red, mid, 0.4)
    call("mid,1.5", "Rich", mid, 1.5)
    call("mid,0.5", "Ceiling", mid, 0.5)
    call("mid,0.5,value", "Ceiling", mid, 0.5, "value")
    call("mid,0.1", "Shade", mid, 0.1)
    return out, fns
end

local function dataPath() return stub.PLUGIN_DIR .. "tests/data/style_snapshot.lua" end

T.test("style: every token and resolved color matches the S1 snapshot", function()
    local want = dofile(dataPath())
    local got = snapshot(load())
    local bad, n = {}, 0
    for name, v in pairs(want.values) do
        n = n + 1
        if got[name] ~= v then bad[#bad + 1] = ("%s\n  want %s\n  got  %s"):format(name, v, tostring(got[name])) end
    end
    table.sort(bad)
    T.truthy(n >= 240,"the snapshot holds " .. n .. " values")
    T.eq(table.concat(bad, "\n"), "", "values that moved")
end)

T.test("style: every function the snapshot names is still there", function()
    local want = dofile(dataPath())
    local S = source(load())
    for _, name in ipairs(want.functions) do T.eq(type(S[name]), "function", name) end
end)

T.test("style: every text role names a font key Media resolves", function()
    local ns = load()
    local S = source(ns)
    -- Roles follow PinnoUI's General fonts (ledger 1.9ah item 1); untouched, each draws the
    -- curated General default (D11). FILLED_FONTS keeps what earlier builds wrote.
    local face = { heading = "AsapCondensed600", body = "AsapCondensed600", numbers = "AsapCondensed500", title = "AsapCondensed700Italic" }
    local filled = { heading = "Pinline600", title = "Pinline600", body = "Pinline600", numbers = "Pinline450Tabular" }
    for role, r in pairs(S.TYPE) do
        T.eq(type(r.font), "string", role .. " has a font key")
        local key = ns.Media.Fonts[r.font] and r.font or ns.Media.GeneralPick(r.font)
        T.truthy(ns.Media.Fonts[key], role .. " resolves through Media.Fonts")
        T.eq(ns.Media.FontFile(r.font), ns.Media.Fonts[face[role]], role .. " draws the curated default")
        T.eq(S.FILLED_FONTS[role == "numbers" and "numbers" or "body"], filled[role], role .. ": the filled font earlier builds wrote")
    end
end)

-- Writes the snapshot. Run once, on purpose, when a look change is approved.
if os.getenv("PU_WRITE_STYLE_SNAPSHOT") then
    local values, fns = snapshot(load())
    local names = {}
    for k in pairs(values) do names[#names + 1] = k end
    table.sort(names)
    local f = assert(io.open(dataPath(), "w"))
    f:write("-- Generated by tests/Look/test_style.lua (PU_WRITE_STYLE_SNAPSHOT=1). Never edit by hand.\n")
    f:write("return {\n    values = {\n")
    for _, k in ipairs(names) do f:write(("        [%q] = %q,\n"):format(k, values[k])) end
    f:write("    },\n    functions = {\n")
    for _, k in ipairs(fns) do f:write(("        %q,\n"):format(k)) end
    f:write("    },\n}\n")
    f:close()
end

T.test("style: the letters on a class or quality color are black, and white only where black cannot be read", function()
    local S = load().Style
    for token, pair in pairs(S.M028.classes) do
        T.truthy(S.Light(S.Letters(pair[1])) < 0.06, token .. ": black")
    end
    for q, c in pairs(S.QUALITY) do T.truthy(S.Light(S.Letters(c)) < 0.06, "quality " .. q .. ": black") end
    T.deq(S.Letters(S.COMIC.gold), S.COMIC.ink, "the ink itself where it reads")
    T.deq(S.Letters(S.COMIC.button.fill), S.COMIC.white, "a dark plate")
    T.deq(S.Letters(S.Hex("7d1f1b")), S.COMIC.white, "a deep red")
end)
