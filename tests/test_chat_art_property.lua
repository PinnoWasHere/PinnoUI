local P = require("chat_art_property")

-- The chat reconciler's properties (docs/tasks/p1-chat-art-hide.yaml, corrections.round5), on
-- Daylight UI's real chat module. Seeded random sequences of events drive one world. After
-- every step and the runs it asks for, an oracle that owns its own model of the world (see
-- chat_art_property.lua) reads the frames, anchors, alphas, claims, holds and stored settings
-- and compares them with what the model says, never with the product's own bookkeeping.
--
-- PROPERTY_SEED and PROPERTY_RUNS (env) replay a run. PROPERTY_MUTATIONS=1 runs the mutation
-- table instead: every mutation must fail the run. PROPERTY_MUTATION=<text> runs only the
-- mutations whose name holds it. PROPERTY_TRACE=1 prints the stack of each call made inside a
-- Daylight UI callback.

local SEED = tonumber(os.getenv("PROPERTY_SEED") or "") or 20261214
local RUNS = tonumber(os.getenv("PROPERTY_RUNS") or "") or 64
local RELOADS = 4

local function report(f)
    return ("seed %s, step %s%s: %s\n  after: %s"):format(tostring(f.seed), tostring(f.step),
        f.phase and (", " .. f.phase) or "", f.what, f.log or "")
end

if os.getenv("PROPERTY_MUTATIONS") == "1" then
    T.test("chat art property: every mutation of the product fails the run", function()
        local runs = tonumber(os.getenv("PROPERTY_MUTATION_RUNS") or "") or 60
        local escaped = {}
        local only = os.getenv("PROPERTY_MUTATION")
        for _, m in ipairs(P.MUTATIONS) do
            if only and not m.name:find(only, 1, true) then goto next end
            local f = P.Mutant(m, { seed = SEED, runs = runs, reloads = RELOADS })
            if f then
                local at = f.phase == "the login" and "at the login"
                    or ("sequence %d step %d%s"):format(f.seed - SEED, f.step or 0, f.phase and (", " .. f.phase) or "")
                io.write(("    caught  %-52s %s: %s\n"):format(m.name, at, (f.what:gsub("\n.*", ""):sub(1, 110))))
            else
                escaped[#escaped + 1] = m.name
                io.write(("    ESCAPED %s\n"):format(m.name))
            end
            ::next::
        end
        T.eq(#escaped, 0, "escaped: " .. table.concat(escaped, ", "))
    end)
    return
end

T.test("chat art property: seeded event sequences keep every piece where the test's own model puts it", function()
    local f, done = P.Run({ seed = SEED, runs = RUNS, reloads = RELOADS })
    if f then error(report(f), 0) end
    T.eq(done.steps, RUNS * P.STEPS, "every step checked")
    T.eq(done.reloads, RELOADS, "logouts and reloads")
    io.write(("    property: %d sequences of %d steps, %d reloads, seed %d\n"):format(RUNS, P.STEPS, done.reloads, SEED))
end)
