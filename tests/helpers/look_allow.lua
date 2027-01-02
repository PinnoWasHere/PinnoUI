-- Reviewed exceptions for the look check (tests/Core/test_look.lua). Each ban has its own table,
-- keyed "file|the line's code, trimmed", where file is the path the .toc lists. The value is
-- the reason, or { reason, n = count } when the same line occurs count times in the file.
-- An entry that no longer matches its count fails, so the table only shrinks.
--
-- "existing" marks a line that was there when the ban arrived. It moves to its owner file
-- under its own task; the entry goes with it.

return {
    colorCall = {
        ["Daylight.lua|fs:SetShadowColor(0, 0, 0, 0)"] =
            "no shadow at all on Daylight UI's own text (the channel's name), not a color",
        ["Look/Construct.lua|Construct.HorizonEase = Construct.Bezier(0.2, 0.85, 0.25, 1)"] =
            "an easing curve's control points (Chromatic Horizon), not a color",
        ["Look/Construct.lua|Construct.ControlEase = Construct.Bezier(0.22, 0.7, 0.2, 1)"] =
            "an easing curve's control points (059-J's control motion), not a color",
        ["Look/Construct.lua|Construct.SweepEase = Construct.Bezier(0.16, 1, 0.3, 1)"] =
            "an easing curve's control points (059-J's Inset Sweep), not a color",
        ["Look/Construct.lua|Construct.CssEase = Construct.Bezier(0.25, 0.1, 0.25, 1)"] =
            "an easing curve's control points (CSS ease, the Fuse's hover growth), not a color",
        ['Settings/WorkspacePlayer.lua|amount("Seconds to open", "eyes.time", 0, 1, 0.01) },'] =
            "a slider's lowest, highest and step, not a color",
    },
    textLine = {
        ["Look/Burst.lua|Render.Single(t)"] = "Burst.Letters itself, the one line of copies",
    },
    hexString = {
        ["PenUltimateUI.lua|color = \"d5b47c\","] =
            "the plugin's list color is read at registration, and PenUltimateUI.lua loads before Style.lua in the toc",
    },
}
