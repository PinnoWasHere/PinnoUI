-- The reads the secret-use scanner reports that are safe but cannot be rewritten into a form it
-- proves (docs/tasks/secret-scanner-model.yaml). Each entry names the file, the function header
-- the scan reads, the report exactly as the scanner prints it, how many identical reports it
-- clears (count, 1 when absent), and why the read is safe. test_target_scan.lua fails on an
-- entry whose read is no longer in its function or that no scan reports exactly count times.

local PLAIN_FLAG = "Looks up the game function its caller names: every caller passes a literal API name"
    .. " (IsPVPTimerRunning, and gameFlag's UnitIsGroupLeader, IsResting, UnitIsPVP, UnitIsPVPFreeForAll,"
    .. " UnitIsAFK, UnitIsDND). The lookup reads a function, never a tracked value, and the flag v is"
    .. " tested with secret before the == test."

local ALLOW = {
    { file = "UnitFrames/Player.lua", fn = "local function plainFlag(name, ...)",
        read = "cannot verify rawget: local fnn = rawget(_G, name)", reason = PLAIN_FLAG },
    { file = "UnitFrames/Player.lua", fn = "local function plainFlag(name, ...)",
        read = "cannot verify _G: local fnn = rawget(_G, name)", reason = PLAIN_FLAG },
    { file = "UnitFrames/Player.lua", fn = "    local function waited(frame, m)", read = "m: if m < hi then",
        reason = "m is the fade's alpha before the line m = a: I.FadePaint receives it from Daylight UI's fade,"
            .. " and I.Range repaints with the stored fade alpha or 1. It holds the game's a only after"
            .. " plain(a) is true, and the comparison runs before that." },
    { file = "UnitFrames/Raid.lua", fn = "function Raid.Settings(",
        read = "cannot verify rawget: for _, key in ipairs(follow.keys) do view[key] = allowed(key, rawget(s, key)) end",
        reason = "Reads the player's saved Raid setting by its own key list from the size's saved store; the size"
            .. " n was tested for secrecy by pick before it named the store, and allowed() tests each value." },
    { file = "UnitFrames/Raid.lua", fn = "function Raid.Copy(",
        read = "cannot verify rawget: for _, key in ipairs(follow.keys) do dst[key] = copy(src and rawget(src, key)) end",
        reason = "Copies the player's saved Raid settings by their own key list between two saved stores; both"
            .. " sizes were tested for secrecy by size() before they named the stores." },
    { file = "UnitFrames/Raid.lua", fn = "function Raid.Settings(",
        read = "cannot verify rawget: view[Links.FOLLOW_KEY] = rawget(s, Links.FOLLOW_KEY)",
        reason = "Hands the size's saved follow marks to its view under one constant key, unread. Links.lua"
            .. " tests the set and each mark for secrecy before it reads one." },
    { file = "UnitFrames/Raid.lua", fn = "function Raid.Copy(",
        read = "cannot verify rawget: dst[Links.FOLLOW_KEY] = copy(src and rawget(src, Links.FOLLOW_KEY))",
        reason = "Copies the saved follow marks between two saved stores under one constant key; copy() keeps a"
            .. " secret table whole, and both sizes were tested by size() before they named the stores." },
}

local M = { entries = ALLOW }

-- The reports of one function's scan that no entry allows. An entry clears as many identical
-- reports as its count (1 when it gives none); any more are kept.
function M.filter(file, fn, reports)
    local out, used = {}, {}
    for _, r in ipairs(reports) do
        local allowed = false
        for i, e in ipairs(ALLOW) do
            if not allowed and e.file == file and e.fn == fn and e.read == r and (used[i] or 0) < (e.count or 1) then
                used[i] = (used[i] or 0) + 1
                allowed = true
            end
        end
        if not allowed then out[#out + 1] = r end
    end
    return out
end

return M
