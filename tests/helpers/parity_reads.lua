local stub = require("stub")
local H = require("pu_harness")
local R = require("reads")
local S = require("surface_parity")

-- The parity sweep that finds its own settings (docs/tasks/p3-preview-surfaces.yaml, fixes 2 and 3). While the live surface
-- is made, laid out, painted and hovered, reads.lua notes each setting its code reads and each game fact it asks.
-- Each setting is then changed by its own setter with the page open, one at a time, to its lowest and highest or
-- each choice as Daylight UI's options registry has them, and both sides are compared. One read only while
-- another holds a value is swept while that value stands, and so is one whose row rested until then.
--
-- Every setting read is swept, whichever module's it is, and PenUltimate UI's own by the page's controls. One that cannot
-- be is excused by its own name, with the part that is absent and why. A setting read and never swept fails by
-- name. So does a value that did not take, an excuse for a setting nobody read, a fact asked of the game that
-- facts does not list, and a listed answer never compared.
--
-- A page is { load = function(), id, tab, files = { its surface's files },
--   excused = { ["Scope:path"] = { the absent part, why }, ... }, setters = { { pattern, values, function(w, path, v) },
--   ..., of = the setting it changes when that is another } for settings with no row, or with a setter elsewhere,
--   facts = { [game function] = reason or { answer, ... } },
--   states = { { words, function(w), back, again = a pattern of settings swept once more in it }, ... }, hover = function(w),
--   only = function(path) what this page sweeps of what the page elsewhere opens on, whose own sweep has the rest,
--   early = { a setting, a value, a pattern }: what that value makes Daylight UI read of other modules, found once,
--   name, shares = how many ways the sweep is split, files_as = the name of its test files, test_parity_reads_<files_as>
--   and the number of each when there are more than one }.

local M = {}
local T = rawget(_G, "T")

local World = S.World
local MAX_DEPTH, FILES = 3, 9

-- What pairs with no other setting, by p.alone.
local function told(list, name)
    for _, e in ipairs(list or {}) do if name:find(e[1]) then return e[2] end end
end

local function copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = copy(x) end
    return t
end

local function names(set)
    local out = {}
    for k in pairs(set) do out[#out + 1] = k end
    table.sort(out)
    return out
end

local function split(path) return path:match("^([^:]+):(.*)$") end

-- A share of a page's settings, for a page swept in several files.
local function share(path, n)
    local h = 7
    for i = 1, #path do h = (h * 31 + path:byte(i)) % 65521 end
    return h % n + 1
end

-- == Values ==

local OTHER = { 0.9, 0.15, 0.3 }

-- The values to try for the row that saves a setting, each { value as the row takes it, words }.
local function ofRow(O, row)
    local item, out = row.item, {}
    if item.ends or item.type == "dropdown" then
        local values, order = item.values, item.order
        if item.choices then values, order = item.choices() end
        local keys = {}
        if order then
            for _, k in ipairs(order) do if values[k] ~= nil then keys[#keys + 1] = k end end
        else
            for k in pairs(values or {}) do keys[#keys + 1] = k end
            table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        end

        -- A long list is of files (fonts, bar textures), which all go one way.

        if #keys > FILES then keys = { keys[2], keys[#keys] } end
        for _, k in ipairs(keys) do out[#out + 1] = { k, tostring(k) } end
    elseif item.type == "toggle" then
        out = { { true, "on" }, { false, "off" } }
    elseif item.type == "slider" then
        out = { { item.min, tostring(item.min) }, { item.max, tostring(item.max) } }
    elseif item.type == "color" then
        out = { { { OTHER[1], OTHER[2], OTHER[3], item.alpha and 0.6 or nil }, "red" } }
    elseif item.type == "gradient" then
        out = { { { lo = { 0.9, 0.15, 0.3 }, hi = { 0.1, 0.4, 0.9 } }, "red to blue" } }
    end
    return out
end

-- The values of a setting with no row, from what it holds.
local function ofValue(v)
    if type(v) == "boolean" then return { { not v, tostring(not v) } } end
    if type(v) == "number" then return { { v * 0.5, tostring(v * 0.5) }, { v * 1.5 + 1, tostring(v * 1.5 + 1) } } end
    if type(v) == "table" and type(v[1]) == "number" then return { { { OTHER[1], OTHER[2], OTHER[3], v[4] }, "red" } } end
end

-- == The sweep ==

local Sweep = {}
Sweep.__index = Sweep

-- Daylight UI's row for a setting: the one that saves it, else one that writes it with a setter of its own.
local function rowsBySetter(O)
    local out = {}
    for _, page in ipairs(H.need(O.FindRow, "allPages", "Options.FindRow")()) do
        for _, group in ipairs(page.groups or {}) do
            for _, item in ipairs(group.items or {}) do
                local keys = { unpack(item.alsoKeys or {}) }
                keys[#keys + 1] = item.key
                for _, key in ipairs(keys) do
                    if type(key) == "string" and page.scope and O.VALUE[item.type] and not page.within then
                        local path = page.scope .. ":" .. key
                        out[path] = out[path] or { page = page, item = item, group = group, scope = page.scope, path = key }
                    end
                end
            end
        end
    end
    return out
end

function Sweep:rowOf(path)
    local r = self.rows[path]
    if r == nil then
        local scope, key = split(path)
        self.bySetter = self.bySetter or rowsBySetter(self.w.DUI.Options)
        r = self.w.DUI.Options.FindRow(scope, key) or self.bySetter[path] or false
        self.rows[path] = r
    end
    return r
end

-- What page p says of setting path: { pattern, values, set }, its values and its own setter.
function Sweep:givenOf(path)
    for _, g in ipairs(self.p.setters or {}) do if path:find(g[1]) then return g end end
end

function Sweep:rests(path)
    local r = self:rowOf(path)
    if not r then return false end
    local O = self.w.DUI.Options
    return O.Within(r, function() return O.IsHidden(r.page, r.item) or O.IsDisabled(r.page, r.item) end) == true
end

local function owned(path) return path:find("^PenUltimateUI:") ~= nil end

-- Why path is not swept, or nil. One of Daylight UI's that PenUltimate UI holds shows the value of its control, which is
-- swept, and is Daylight UI's again once changed there.
function Sweep:excused(path)
    local e = self.p.excused[path]
    if e then return e[1] .. ": " .. e[2] end
    if path:find("^PenUltimateUI:instances%..+%.begun$") then return "first use: Layout.Store takes the ready-made profile's mark off, and no page shows it" end
    if self.held[path] == nil then self.held[path] = self.w.DUI.APIReport.HeldBy(split(path)) ~= nil end
    return self.held[path] and "held by PenUltimate UI" or nil
end

-- Whether path is this page's to sweep. PenUltimate UI's own are swept by the page's controls.
function Sweep:mine(path)
    local p = self.p
    if p.only and not p.only(path) and not (p.elsewhere and not self.elsewhere[path]) then return false end
    return not owned(path) and not self:excused(path)
end

function Sweep:wants(path) return not self.done[path] and self:mine(path) end

-- What setting path holds now. A mover's key has a dot of its own (general.frameScales).
function Sweep:stored(path)
    local scope, key = split(path)
    local v = self.w.DUI:Get(scope, key)
    if type(v) ~= "nil" then return self.spy.Copy(v) end
    local a, b = key:match("^([^.]+)%.(.+)$")
    local t = a and self.w.DUI:Get(scope, a)
    if type(t) == "table" then return self.spy.Copy(t[b]) end
end

local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

-- Changes setting path to v as its own setter does.
function Sweep:put(path, v, row)
    local w, scope, key = self.w, split(path)
    local O = w.DUI.Options
    if row and not self:rests(path) then
        O.Within(row, function() return O.Set(row.page, row.item, copy(v)) end)
    elseif row and (row.item.ends or row.item.set) then
        O.Within(row, function() return O.Set(row.page, row.item, copy(v)) end)
    else
        w.DUI:Set(scope, key, copy(v))
    end
    stub.RunTimers()
end

-- What Daylight UI's row shows. An opacity only where the row has one.
function Sweep:read(row)
    local O = self.w.DUI.Options
    local v = self.spy.Copy(O.Within(row, function() return O.Get(row.page, row.item) end))
    if row.item.type == "color" and type(v) == "table" then return { v[1], v[2], v[3], row.item.alpha and v[4] or nil } end
    return v
end

function Sweep:compare(words)
    local w = self.w
    w:check(words)
    for name, answers in pairs(self.spy.asked) do
        for a, state in pairs(answers) do if state == "new" then answers[a] = "compared" end end
    end
end

function Sweep:visit(path, before, depth)
    if self.done[path] then return end
    self.done[path] = true
    local w, scope, key = self.w, split(path)
    local row = self:rowOf(path)
    local given = self:givenOf(path)
    local values
    if given then
        values = {}
        local list = type(given[2]) == "function" and given[2](w, key) or given[2]
        for _, v in ipairs(list) do values[#values + 1] = { v, type(v) == "table" and "red" or tostring(v) } end
    elseif row then
        values = ofRow(w.DUI.Options, row)
    else
        values = ofValue(w.DUI:Get(scope, key))
    end
    if not values or #values == 0 then
        self.lost[#self.lost + 1] = path .. " (no row in Daylight UI's options and no values given)"
        return
    end
    self.swept = self.swept + 1
    local was, shows = self:stored(path), given and given.of or path
    local seen = self:stored(shows)
    for i, v in ipairs(values) do
        local resting = {}
        if depth < MAX_DEPTH then
            for _, p in ipairs(self.spy.order) do if self:wants(p) and self:rests(p) then resting[p] = true end end
        end
        local known = #self.spy.order
        if given and given[3] then
            given[3](w, key, v[1])
            stub.RunTimers()
        else
            self:put(path, v[1], row)
        end

        -- The value took: its row reads it back. One with a setter of its own holds another value than before, though the
        -- first tried may be the one it had.

        local now, took = self:stored(shows), nil
        if row and not given then
            took = same(self:read(row), v[1])
        else
            took = not same(now, seen) or i == 1 and #values > 1
        end
        if not took then
            self.lost[#self.lost + 1] = path .. " (" .. v[2] .. " did not take)"
        end
        seen = now
        local at = before .. path .. " = " .. v[2]
        self:compare(at)
        if depth < MAX_DEPTH then
            local new = { unpack(self.spy.order, known + 1) }
            table.sort(new)
            for _, p in ipairs(new) do
                if self:wants(p) and not self:rests(p) then self:visit(p, at .. ", ", depth + 1) end
            end
            for _, p in ipairs(names(resting)) do
                if self:wants(p) and not self:rests(p) then self:visit(p, at .. ", ", depth + 1) end
            end
        end
    end
    if given and given[3] then given[3](w, key, was) else w.DUI:Set(scope, key, was) end
    stub.RunTimers()
end

-- The PenUltimate UI settings the page's controls write, on every tab.
local function controlled(w, spy, id, tabs)
    local out = {}
    for _, tab in ipairs(tabs) do
        if type(tab) == "table" then w:open(tab[1], tab[2]) else w:open(id, tab) end
        for _, e in ipairs(w:controls()) do
            for k in pairs(spy.written) do spy.written[k] = nil end
            local v = e.c.o.get()
            if type(v) == "nil" then v = false end
            pcall(e.c.o.set, v)
            for k in pairs(spy.written) do out[k] = true end
        end
        stub.RunTimers()
    end
    return out
end

-- Loads page p's world with its reads noted, and sweeps share i of n of its settings. Returns the world and the sweep.
function M.run(p, i, n)
    local spy = R.New({ files = p.files })
    local w = p.load()
    w.spy = spy
    local WPv = w.ns.WorkspacePreview
    local begin, scale = WPv.FitBegin, WPv.FitScale
    WPv.FitBegin = function(...) spy.aside = true; return begin(...) end
    WPv.FitScale = function(...) spy.aside = false; return scale(...) end
    local s = setmetatable({ w = w, p = p, spy = spy, done = {}, rows = {}, lost = {}, held = {}, told = {}, swept = 0, elsewhere = {} }, Sweep)

    -- What the page that has the rest reads as it opens, which its own shares sweep.

    local rest = p.elsewhere
    if rest then
        w:open(rest.id, rest.tab)
        if rest.setup then rest.setup(w) end
        s:compare("as " .. rest.name .. " open")
        for path in pairs(spy.keys) do s.elsewhere[path] = true end
    end
    w:open(p.id, p.tab)
    if p.setup then p.setup(w) end
    if p.hover then p.hover(w) end
    s:compare("as it opens")

    -- What every share has read by now is swept by the one it falls to; what a share finds later is its own.

    s.first = {}
    for _, path in ipairs(spy.order) do s.first[path] = share(path, n or 1) end
    local early = p.early
    if early and (n or 1) > 1 then
        s:hold(early[1], early[2])()
        for _, path in ipairs(spy.order) do
            if not s.first[path] and path:find(early[3]) then s.first[path] = share(path, n) end
        end
    end
    s.i = i or 1

    s:all("")
    s:compare("everything back")
    return w, s
end

-- Whether a setting falls to this share: one every share has read as the page opened may be another's.
-- again: a pattern of those every share has read that this one sweeps now all the same.
function Sweep:falls(path)
    return self:wants(path) and ((self.first[path] or self.i) == self.i or (self.again ~= nil and path:find(self.again) ~= nil))
end

-- Sweeps all that is read and not swept yet, those whose row rests last. In the order of their names, so every run
-- sweeps alike; what a pass brings to light is the next one's.
function Sweep:all(before)
    for _, resting in ipairs({ false, true }) do
        local more
        repeat
            more = false
            local list = { unpack(self.spy.order) }
            table.sort(list)
            for _, path in ipairs(list) do
                if self:falls(path) and (resting or not self:rests(path)) then
                    self:visit(path, before, 1)
                    more = true
                end
            end
        until not more
    end
end

-- The states of the page, one after another, on the world of sweep s. A setting one of them reads first is swept in it.
function M.states(s)
    for _, x in ipairs(s.p.states or {}) do
        x[2](s.w)
        stub.RunTimers()
        s:compare("state: " .. x[1])
        for path in pairs(x.again and s.done or {}) do if path:find(x.again) then s.done[path] = nil end end
        s.again = x.again
        s:all("state " .. x[1] .. ", ")
        if x[3] then
            x[3](s.w)
            stub.RunTimers()
        end
        s.again = nil
    end
end

-- What was read and never swept, here or by the share or page it falls to: sorted lines. tabs: the page's, whose
-- controls sweep PenUltimate UI's own settings.
function M.unswept(s, tabs)
    local out, spy, p = {}, s.spy, s.p
    for _, l in ipairs(s.lost) do out[#out + 1] = "a setting: " .. l end
    local known = #spy.order
    local controls = controlled(s.w, spy, p.id, tabs)

    -- Every share walks the controls. What that alone reads is the first share's, which has the states.

    for i = known + 1, #spy.order do s.first[spy.order[i]] = 1 end
    for _, path in ipairs({ unpack(spy.order) }) do
        local why = s:excused(path)
        if why then
            s.told[path] = why
        elseif owned(path) then
            local set = false
            for _, k in ipairs(p.same and p.same(path) or { path }) do set = set or controls[k] end
            if not set then out[#out + 1] = "a setting: " .. path .. " (no control of the page writes it)" end
        elseif s:falls(path) then
            out[#out + 1] = "a setting: " .. path .. " (read, and never swept)"
        end
    end
    for path in pairs(p.excused) do
        if s.i == 1 and not spy.keys[path] and not (p.sometimes and p.sometimes[path]) then out[#out + 1] = "an excuse: " .. path .. " (nothing reads it)" end
    end
    table.sort(out)
    return out
end

-- Facts asked and not told of, and answers listed and never compared.
function M.unasked(s)
    local out = {}
    for name in pairs(s.spy.asked) do
        if s.p.facts[name] == nil then
            local a = {}
            for k in pairs(s.spy.asked[name]) do a[#a + 1] = k end
            table.sort(a)
            out[#out + 1] = "a fact: " .. name .. " (" .. table.concat(a, ", "):sub(1, 100) .. ")"
        end
    end
    for name, want in pairs(s.p.facts) do
        for _, a in ipairs(type(want) == "table" and want or {}) do
            local got = s.spy.asked[name]
            if not (got and got[a] == "compared") then out[#out + 1] = "a fact's state never compared: " .. name .. " = " .. a end
        end
    end
    table.sort(out)
    return out
end

-- What page p's test files lack: every share, and the page its own leaves the rest to, has one that runs.
local untested
function untested(p)
    local out = {}
    local here = debug.getinfo(1, "S").source:gsub("^@", ""):match("^(.*[/\\])")
    for k = 1, p.shares do
        local file = "test_parity_reads_" .. p.files_as .. (p.shares > 1 and k or "") .. ".lua"
        local fh = io.open(here .. "../Parity/" .. file, "rb")
        local text = fh and fh:read("*a") or ""
        if fh then fh:close() end
        if not text:find("M.test%(R%.%w+" .. (p.shares > 1 and ", " .. k or "") .. "%)") then out[#out + 1] = "a test file: " .. file end
    end
    if p.elsewhere then for _, l in ipairs(untested(p.elsewhere)) do out[#out + 1] = l end end
    return out
end

-- The test of share i of page p's settings. PARITY_READS prints its counts, and PARITY_LIST names a folder for the list
-- of what it read. The first share has the page's states too.
function M.test(p, i)
    local name, n = p.name, p.shares
    i = i or 1
    T.test(("parity reads: %s, %d of %d"):format(name, i, n), function()
        local w, s = M.run(p, i, n)
        if i == 1 then M.states(s) end
        local missing = M.unswept(s, p.tabs)
        for _, l in ipairs(untested(p)) do missing[#missing + 1] = l end
        for _, l in ipairs(M.unasked(s)) do
            if i == 1 or not l:find("never compared") then missing[#missing + 1] = l end
        end
        local held = 0
        for _ in pairs(s.told) do held = held + 1 end
        if os.getenv("PARITY_READS") then
            print(("%s %d/%d: %d settings read, %d swept, %d told of, %d checks, %d differ"):format(name, i, n, #s.spy.order, s.swept, held,
                w.count, #w.found))
        end
        local list = os.getenv("PARITY_LIST")
        if list then
            local fh = assert(io.open(("%s/%s%d.txt"):format(list, p.files_as, i), "w"))
            for _, path in ipairs(s.spy.order) do fh:write(path, "\t", s.done[path] and "swept" or s:excused(path) or "elsewhere", "\n") end
            fh:close()
        end
        T.eq(table.concat(missing, "\n"), "", "read and never compared")
        T.truthy(s.swept > 0, "it swept something")
        w:clean(name)
    end)
end

-- The values another setting's row has, for one without a row of its own.
function M.Like(path)
    return function(w)
        local row, out = w.DUI.Options.FindRow(split(path)), {}
        for i, v in ipairs(ofRow(w.DUI.Options, assert(row, "no row for " .. path))) do out[i] = v[1] end
        return out
    end
end

-- == Two at a time ==

-- The values of setting path to pair with another's: its first and last.
function Sweep:ends(path)
    local row, given = self:rowOf(path), self:givenOf(path)
    local list = {}
    if given then
        for _, v in ipairs(type(given[2]) == "function" and given[2](self.w, select(2, split(path))) or given[2]) do list[#list + 1] = v end
    elseif row then
        for _, v in ipairs(ofRow(self.w.DUI.Options, row)) do list[#list + 1] = v[1] end
    else
        for _, v in ipairs(ofValue(self.w.DUI:Get(split(path))) or {}) do list[#list + 1] = v[1] end
    end

    -- A false end is one too, so it is kept by its place.

    local ends = { n = math.min(#list, 2), list[1] }
    if ends.n == 2 then ends[2] = list[#list] end
    return ends
end

-- Sets path to v, and returns the function that puts it back.
function Sweep:hold(path, v)
    local w, scope, key = self.w, split(path)
    local given, was = self:givenOf(path), self:stored(path)
    local function to(x)
        if given and given[3] then given[3](w, key, x) else self:put(path, x, self:rowOf(path)) end
        stub.RunTimers()
    end
    to(v)
    return function()
        if given and given[3] then to(was) else w.DUI:Set(scope, key, was) end
        stub.RunTimers()
    end
end

-- Share i of n of page p's pairs: two settings of the surface's own module that one function of the live code reads
-- for itself, both changed. The pairs come from what is read as the page opens and while each setting in turn holds
-- each end of its range. p.apart: patterns whose capture names one of many alike (a buff category, a text's font); two
-- of them are no pair. p.alone: { pattern, reason } of settings that pair with none: each is swept by itself, and moves
-- or colors nothing there that another setting does too.
function M.pairsTest(name, p, i, n)
    T.test(("parity reads: %s, two at a time, %d of %d"):format(name, i or 1, n or 1), function()
        local w, s = M.run(setmetatable({ only = function() return false end, elsewhere = false }, { __index = p }))
        s.p = p
        for _, path in ipairs({ unpack(s.spy.order) }) do
            if s:wants(path) and not path:find("^general:") and not told(p.alone, path) then
                for _, v in ipairs(s:ends(path)) do s:hold(path, v)() end
            end
        end
        local readers, seen, list, count = {}, {}, {}, 0
        local function alike(a, b)
            for _, pattern in ipairs(p.apart or {}) do
                local x, y = a:match(pattern), b:match(pattern)
                if x and y and x ~= y then return true end
            end
            return false
        end
        for _, path in ipairs(s.spy.order) do
            if s:wants(path) and not path:find("^general:") and not told(p.alone, path) and s:ends(path).n > 0 then
                for f in pairs(s.spy.keys[path]) do
                    readers[f] = readers[f] or {}
                    table.insert(readers[f], path)
                end
            end
        end
        for _, f in ipairs(names(readers)) do
            local r = readers[f]
            table.sort(r)
            for a = 1, #r do
                for b = a + 1, #r do
                    local key = r[a] .. " with " .. r[b]
                    if not (seen[key] or alike(r[a], r[b])) and share(key, n or 1) == (i or 1) then
                        seen[key] = true
                        list[r[a]] = list[r[a]] or {}
                        table.insert(list[r[a]], r[b])
                        count = count + 1
                    end
                end
            end
        end
        for _, first in ipairs(names(list)) do
            for _, v in ipairs(s:ends(first)) do
                local back = s:hold(first, v)
                for _, second in ipairs(list[first]) do
                    local b = s:ends(second)
                    local last = b[b.n]
                    local back2 = s:hold(second, last)
                    s:compare(("%s = %s with %s = %s"):format(first, tostring(v), second, tostring(last)))
                    back2()
                end
                back()
            end
        end
        if os.getenv("PARITY_READS") then print(("%s: %d pairs, %d checks, %d differ"):format(name, count, w.count, #w.found)) end
        T.truthy(count > 0, "it paired something")
        w:clean(name)
    end)
end

return M
