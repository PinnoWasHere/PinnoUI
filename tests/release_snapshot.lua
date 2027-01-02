-- Records what a player of a released PenUltimate UI has, on both games, for tests/Core/test_release_moves.lua: the saved file
-- after a session, every setting's value, and where each frame stands. Run it from the addon's folder on the
-- release's unpacked zip, as the release script does:
--   luajit tests/release_snapshot.lua <version> <folder>/PenUltimateUI/PenUltimateUI.toc

local VERSION, TOC = arg[1], arg[2]
assert(VERSION and TOC, "luajit tests/release_snapshot.lua <version> <the release's PenUltimateUI.toc>")

if jit then jit.off() end
local path = "tests/pu_harness.lua"
local fh = assert(io.open(path, "rb"), "run it from the addon's folder")
local text = fh:read("*a")
fh:close()
local H = assert(load(text, "@" .. path))()
H.install()
local stub = require("stub")
stub.PLUGIN_TOC = TOC:gsub("\\", "/")
stub.PLUGIN_DIR = stub.PLUGIN_TOC:match("^(.*/)")

-- The helpers check their own steps.
_G.T = {
    eq = function(got, want, what) assert(got == want, (what or "eq") .. ": " .. tostring(got) .. ", expected " .. tostring(want)) end,
    truthy = function(v, what) return assert(v, what) end,
}

local Check = require("release_check")
for _, game in ipairs({ "forever", "retail" }) do
    local file = "tests/data/release_" .. game .. ".lua"
    Check.Write(file, VERSION, Check.Snapshot(game))
    print(file .. " written for " .. VERSION)
end
