local stub = require("stub")
local H = require("pu_harness")

-- The drag sweep, shared by the test_lag_drag_<file>.lua files. Each calls register with its
-- own pages (FILES), so the sweep runs in one process per file.
--
-- Every slider on every PinnoUI Settings page, and the Settings grip, held and
-- dragged on the real pinned Daylight UI chat and info panel, with the instruction counter
-- of test_lag.lua. The contract (D15, owner 2026-12-20; docs/contracts/settings.md 6.4): a slider
-- stores each changed value as it draws it, so the live frames and the Settings Preview follow
-- the drag, and its release stores nothing more; the grip lays the window out live and stores
-- the size on release. A slider gesture is mouse down, 60 frames with a still pointer, 60 with a
-- moving one, mouse up. Fails when:
--   * a frame with an unchanged value writes anything (the control's set, me.SetSetting, a
--     plugin DUI:Set, a stored value, Workspace.Refresh), or one frame writes twice;
--   * an Override, a release (API.Off) or a stand-in happens while held, or Settings is laid
--     out in full or builds a page while held;
--   * the readout does not follow the drag, or the stored value after release is not the one the
--     slider showed at the last held frame, or Daylight UI does not hold what the drag wrote, or
--     a value written into Daylight UI is not put back;
--   * a changed value is not stored in the frame that drew it, or the release writes, for a
--     slider not listed under DEPARTS.release;
--   * a slider hidden mid-drag keeps dragging once it is back;
--   * a frame of a held drag runs more Lua instructions than the slider's budget, or under half
--     of it (a speed-up: lower the budget);
--   * the grip hides while held, misses its release, or stores a size other than the drawn one.
-- A departure HEAD does not build yet is listed per slider with where it is recorded; the
-- sweep fails when a listed departure stops happening, so the clause then binds, and when an
-- unlisted slider shows one.

-- The contract clauses a slider may depart from, each with where it is recorded
-- (docs/tasks/done/slider-interaction-defects.md). A SLIDERS row lists the ones it shows.
local DEPARTS = {
    -- Stores a changed value later than the frame that drew it, or writes on release.
    release = "D15 (owner, 2026-12-20): every setting applies live while it changes; the game's UI scale resizes Settings under the pointer, so it waits (Controls o.onRelease)",
    -- A changed value that changes the preview's height lays Settings out in full
    -- (Workspace.Refresh calls Workspace.Layout()), every page control reflowed, on each change.
    relayout = "slider-interaction-defects.md item 2; plan accountability-2026-12.md 2.3 ('Settings is"
        .. " rebuilt'), PROJECT-RULES.md 3 ('Per-frame work is bounded'), settings.md line 516 (in 5.2,"
        .. " 'Dependents refresh in place at the commit. Nothing rebuilds')",
    -- Hidden while held, it keeps its OnUpdate; shown again, it follows the pointer with the
    -- button up.
    hidden = "slider-interaction-defects.md item 3; settings.md 5.3: the field hidden mid-drag commits the"
        .. " last previewed value once",
}

-- Every slider the sweep meets. kind: who owns the value. "pinno" is PinnoUI's;
-- "daylight" is a Workspace.Consumed row written by me.SetSetting; "internal" is Daylight UI's
-- value written by the adapter's registered DUI:Set (internals.md). budget: Lua instructions in
-- the worst frame of a held drag, the plugin's OnUpdates and all they call, the fake game's
-- widgets included; measured on the fixed slider (task slider-interaction-defects) plus about a
-- fifth. departs: the DEPARTS entries it shows today. A slider missing here fails.
-- Raised 2026-12-18 (p3-portraits review 5), measured by Codex in review 6. Target Appearance
-- went from 14700 to 15100 (budget 15000 to 15600, 5 sliders) and target Cast bar from 13900 to
-- 14200 (14000 to 14600, 5). Minimap Map size rose 900 (21000 to 22200) and Strip height 800
-- (16800 to 17400): Layout's secret tests (Layout.Store, Layout.Peek) give 600 and 500 of it and
-- Player.lua's review 5 changes the other 300 each. The test world's issecretvalue
-- runs as Lua; the client's is a C call.
-- Lowered 2026-12-18 (p3-settings-global review 1): a reset mark no longer paints its unchanged
-- ink again on each held frame, so 55 sliders that drag with their mark showing fell under half
-- their budgets (Visibility opacity 32000 to 11700, the plates' Body and Rail rows 42000 to
-- 14900, the secondary frames' predictions and rails about 52000 to 25000); each is its measure
-- plus about a fifth. S1 raised 36 rows for its link stage. 35 are back at their earlier budgets,
-- which they now meet. The one exception is the selected text's Size under the rail
-- (RAIL_TEXT_SLIDERS): its earlier budget was 13000 and it measures 13100 (see there).
local SLIDERS = {
    ["meters / Details window / Details footer height"] = { "pinno", 339000, "" }, -- measured 329100
    ["meters / Details window / Details header height"] = { "pinno", 410800, "" }, -- measured 398800
    ["meters / Details window / Details height"] = { "pinno", 823000, "" }, -- measured 799000
    ["meters / Details window / Details name size"] = { "pinno", 337200, "" }, -- measured 327400
    ["meters / Details window / Details section gap"] = { "pinno", 339000, "" }, -- measured 329100
    ["meters / Details window / Details tab height"] = { "pinno", 417300, "" }, -- measured 405100
    ["meters / Details window / Details tab width"] = { "pinno", 344500, "" }, -- measured 334500
    ["meters / Details window / Details width"] = { "pinno", 813500, "" }, -- measured 789800
    ["meters / Details window / Player list width"] = { "pinno", 337200, "" }, -- measured 327400
    ["meters / Layout / Width"] = { "pinno", 552900, "" }, -- measured 536800
    ["meters / Layout / Height"] = { "pinno", 254600, "" }, -- measured 247200
    ["meters / Layout / Header height"] = { "pinno", 449000, "" }, -- measured 435900
    ["meters / Layout / Scale %"] = { "pinno", 14000, "" },
    ["meters / Layout / Row height"] = { "pinno", 244000, "" },
    ["meters / Layout / Row spacing"] = { "pinno", 318000, "" }, -- measured 264600 with the sample's icons and header, was 250000
    ["meters / Layout / Track height"] = { "pinno", 244000, "" },
    ["meters / Appearance / Row text size"] = { "pinno", 243000, "" },
    ["meters / Appearance / Value text size"] = { "pinno", 243000, "" },
    ["meters / Appearance / Header text size"] = { "pinno", 477000, "" }, -- measured 397200 with the sample's fight label and clock, was 352000
    ["meters / Appearance / Total label size"] = { "pinno", 243000, "" },
    ["meters / Appearance / Total size"] = { "pinno", 243000, "" },
    ["meters / Appearance / Share label size"] = { "pinno", 243000, "" },
    ["meters / Appearance / Share size"] = { "pinno", 243000, "" },
    ["meters / Appearance / Title opacity"] = { "pinno", 247000, "" },
    ["meters / Appearance / Current / Overall opacity"] = { "pinno", 247000, "" },
    ["meters / Appearance / Fight clock opacity"] = { "pinno", 233700, "" },
    ["meters / Content / Icon size"] = { "pinno", 237700, "" },
    ["meters / Content / Icon gap"] = { "pinno", 237500, "" },
    ["meters / Content / Icon opacity"] = { "pinno", 237600, "" },
    ["meters / Appearance / Row well opacity"] = { "pinno", 243000, "" },
    ["meters / Appearance / Fill opacity"] = { "pinno", 243000, "" },
    ["meters / Appearance / Row text opacity"] = { "pinno", 246000, "" },
    ["meters / Appearance / Body opacity"] = { "pinno", 248000, "" },
    ["meters / Appearance / Border opacity"] = { "pinno", 286000, "" },
    ["meters / Appearance / Border size"] = { "pinno", 350500, "" }, -- measured 340200
    ["meters / Appearance / Shadow opacity"] = { "pinno", 259000, "" },
    ["meters / Appearance / Header line opacity"] = { "pinno", 242000, "" },
    ["meters / Appearance / Line over totals opacity"] = { "pinno", 242000, "" },
    ["meters / Appearance / Totals label opacity"] = { "pinno", 241000, "" },
    ["meters / Appearance / Totals value opacity"] = { "pinno", 241000, "" },
    ["meters / Appearance / Edge emphasis"] = { "pinno", 241000, "" },
    ["meters / Appearance / Overall"] = { "pinno", 289000, "" },

    ["threat / Layout / Docked width"] = { "pinno", 73400, "" }, -- measured 70700
    ["threat / Layout / Header height"] = { "pinno", 74200, "" }, -- measured 72000
    ["threat / Layout / Width"] = { "pinno", 261400, "" }, -- measured 253800
    ["threat / Layout / Scale %"] = { "pinno", 14000, "" },
    ["threat / Layout / Slide time (ms)"] = { "pinno", 92000, "" },
    ["threat / Layout / Tab opacity"] = { "pinno", 93000, "" },
    ["threat / Layout / Row height"] = { "pinno", 97000, "" },
    ["threat / Layout / Row spacing"] = { "pinno", 154000, "" },
    ["threat / Layout / Track height"] = { "pinno", 92000, "" },
    ["threat / Appearance / Row text size"] = { "pinno", 92000, "" },
    ["threat / Appearance / Value text size"] = { "pinno", 92000, "" },
    ["threat / Appearance / Header text size"] = { "pinno", 94000, "" },
    ["threat / Appearance / Row well opacity"] = { "pinno", 92000, "" },
    ["threat / Appearance / Fill opacity"] = { "pinno", 92000, "" },
    ["threat / Appearance / Row text opacity"] = { "pinno", 92000, "" },
    ["threat / Appearance / Title opacity"] = { "pinno", 92000, "" },
    ["threat / Appearance / Body opacity"] = { "pinno", 95000, "" },
    ["threat / Appearance / Border opacity"] = { "pinno", 103000, "" },
    ["threat / Appearance / Border size"] = { "pinno", 168000, "" },
    ["threat / Appearance / Shadow opacity"] = { "pinno", 96000, "" },
    ["threat / Appearance / Header line opacity"] = { "pinno", 91000, "" },
    ["threat / Appearance / Edge emphasis"] = { "pinno", 91000, "" },
    ["threat / Appearance / Overall"] = { "pinno", 103000, "" },

    ["chat / Layout / Tab height (px)"] = { "pinno", 175000, "" }, -- measured 166600
    ["chat / Appearance / Chat text size"] = { "internal", 13000, "" },
    ["chat / Appearance / Line spacing"] = { "daylight", 324000, "" },
    ["chat / Appearance / Chat tab text size"] = { "daylight", 324000, "" },
    ["chat / Appearance / Unread count text size"] = { "pinno", 235000, "" }, -- measured 223800 with the preview fitting the live tab row
    ["chat / Appearance / Unread count opacity"] = { "pinno", 140000, "" }, -- measured 122500 with the preview fitting the live tab row
    ["chat / Appearance / Tab height (px)"] = { "pinno", 143200, "" }, -- measured 123700 with the preview fitting the live tab row
    ["chat / Appearance / Gap under the rail (px)"] = { "pinno", 209000, "" },
    -- The pad moves the header icons' right end too, so each change lays them out again.

    ["chat / Appearance / Padding round the lines (px)"] = { "pinno", 696000, "" },
    ["chat / Appearance / Rail opacity"] = { "pinno", 149100, "" }, -- measured 129500 with the preview fitting the live tab row
    ["chat / Appearance / Body opacity"] = { "pinno", 149400, "" }, -- measured 129400 with the preview fitting the live tab row
    ["chat / Appearance / Border opacity"] = { "pinno", 156000, "" },
    ["chat / Appearance / Border thickness (px)"] = { "pinno", 444000, "" },
    ["chat / Appearance / Shadow opacity"] = { "pinno", 130000, "" },
    ["chat / Appearance / Shadow softness (px)"] = { "pinno", 270300, "" },
    ["chat / Appearance / Shadow spread (px)"] = { "pinno", 277800, "" },
    ["chat / Appearance / Shadow X (px)"] = { "pinno", 271800, "" }, -- measured 251000 with the preview fitting the live tab row
    ["chat / Appearance / Shadow Y (px)"] = { "pinno", 233600, "" },
    ["chat / Appearance / Underline opacity"] = { "pinno", 141500, "" }, -- measured 123300 with the preview fitting the live tab row
    ["chat / Appearance / Underline thickness (px)"] = { "pinno", 140900, "" }, -- measured 122700 with the preview fitting the live tab row
    ["chat / Appearance / Underline inset (px)"] = { "pinno", 173800, "" }, -- measured 154900 with the preview fitting the live tab row
    ["chat / Appearance / Underline lift (px)"] = { "pinno", 140700, "" }, -- measured 122600 with the preview fitting the live tab row

    -- Each new icon size rasterizes the five glyphs' coverage once (Construct.IconInk, 16 x 16
    -- samples a pixel), then reads it from the cache.

    ["chat / Appearance / Icon opacity"] = { "pinno", 371200, "" }, -- measured 355000 with Daylight UI's accent held on the class color, plus 2 percent
    ["chat / Appearance / Icon size (px)"] = { "pinno", 16700000, "" },
    ["chat / Appearance / Icon spacing (px)"] = { "pinno", 328000, "" },
    ["chat / Appearance / Highlight wash opacity"] = { "pinno", 143600, "" }, -- measured 125400 with the preview fitting the live tab row
    ["chat / Appearance / Active line opacity"] = { "pinno", 143300, "" }, -- measured 125100 with the preview fitting the live tab row
    ["chat / Appearance / Active line size (px)"] = { "pinno", 255400, "" }, -- measured 243200
    ["chat / Appearance / Box opacity"] = { "pinno", 180400, "" }, -- measured 171800
    ["chat / Appearance / Box edge opacity"] = { "pinno", 192300, "" }, -- measured 183100
    ["chat / Appearance / Channel tag opacity"] = { "pinno", 173400, "" }, -- measured 165100
    ["chat / Visibility / Chat message fade time"] = { "daylight", 324000, "" },
    ["chat / Visibility / Opacity"] = { "daylight", 324000, "" },

    -- The xp page re-measured 2026-12-13 with Study 036 B's layers (p1-xp-material): every
    -- repaint carries the ticks and border runs and the soft layers. Fill strength rests on the
    -- curated look (it reaches only Material C); CLASSIC_SLIDERS drags it on the classic look. Bloom opacity's
    -- worst frame places the bloom's pieces again after a frame at 0, where paintSoft lets them go.
    ["xp / Layout / Width"] = { "pinno", 127200, "" }, -- measured 121100 with one read of the pixel a placed piece
    ["xp / Layout / Height"] = { "pinno", 123700, "" }, -- measured 120100
    ["xp / Layout / Scale %"] = { "pinno", 14000, "" },
    ["xp / Appearance / Experience text size"] = { "pinno", 72000, "" },
    ["xp / Appearance / Level darkness"] = { "pinno", 48100, "" }, -- measured 47100
    ["xp / Appearance / Level text opacity"] = { "pinno", 46200, "" }, -- measured 45200
    ["xp / Appearance / Percent darkness"] = { "pinno", 47600, "" }, -- measured 46600
    ["xp / Appearance / Percent text opacity"] = { "pinno", 45600, "" }, -- measured 44700
    ["xp / Appearance / Right darkness"] = { "pinno", 47200, "" }, -- measured 46200
    ["xp / Appearance / Right text opacity"] = { "pinno", 45200, "" }, -- measured 44300
    ["xp / Appearance / Background opacity"] = { "pinno", 65000, "" },
    ["xp / Appearance / Border opacity"] = { "pinno", 66000, "" },
    ["xp / Appearance / Border size"] = { "pinno", 142000, "" },
    ["xp / Appearance / Shadow opacity"] = { "pinno", 66000, "" },
    ["xp / Appearance / Shadow offset"] = { "pinno", 93000, "" },
    ["xp / Appearance / Tick opacity"] = { "pinno", 65000, "" },
    ["xp / Appearance / Tick size"] = { "pinno", 230600, "" },
    ["xp / Gains / Flash height %"] = { "pinno", 52200, "" }, -- measured 51100 with the experience bar's text colors, plus 2 percent
    ["xp / Gains / Flash opacity"] = { "pinno", 51200, "" }, -- measured 50100 with the experience bar's text colors, plus 2 percent
    ["xp / Gains / Gain number opacity"] = { "pinno", 51400, "" }, -- measured 50300 with the experience bar's text colors, plus 2 percent
    ["xp / Gains / Gain number size"] = { "pinno", 50600, "" }, -- measured 49600 with the experience bar's text colors, plus 2 percent
    ["xp / Gains / Light opacity"] = { "pinno", 51000, "" }, -- measured 50000 with the experience bar's text colors, plus 2 percent
    ["xp / Gains / Light width %"] = { "pinno", 52100, "" }, -- measured 51000 with the experience bar's text colors, plus 2 percent
    ["xp / Visibility / Glide (ms)"] = { "pinno", 65000, "" },
    ["xp / Visibility / Opacity"] = { "pinno", 16000, "" },

    -- The Action bars tab, measured 2026-12-13. The panel border's sliders are off in the tour's
    -- world (the border ships off) and are not dragged.
    ["actionbars / Look / Panel fill opacity"] = { "pinno", 13500, "" },

    -- Global appearance's unit frame sliders (p3-settings-global), measured 2026-12-18. They
    -- commit on release, so a held frame draws the slider alone: 11200 on a first gesture and on
    -- a second with the reset mark showing (GLOBAL_SET_PASS, file q), which checks the mark each
    -- frame but no longer repaints it (30100 before review 1).
    ["general / Unit frames / Bloom opacity"] = { "pinno", 13000, "" },
    ["general / Unit frames / Health border opacity"] = { "pinno", 13000, "" },
    ["general / Unit frames / Health border thickness (px)"] = { "pinno", 13000, "" },
    ["general / Unit frames / Health shadow opacity"] = { "pinno", 13000, "" },
    ["general / Unit frames / Power opacity"] = { "pinno", 13000, "" },

    -- Global appearance's cast bar sliders (docs/tasks/global-links-casts.yaml), measured 2026-12-23: each
    -- step draws the preview's five bars. The measure plus a fifth.
    ["general / Colors / Title bars opacity"] = { "pinno", 185400, "" }, -- 181700
    ["general / Colors / Title bar dots opacity"] = { "pinno", 185400, "" }, -- 181700
    ["general / Colors / Box headers opacity"] = { "pinno", 185400, "" }, -- 181700
    ["general / Colors / Bar strip opacity"] = { "pinno", 185400, "" }, -- 181700
    ["general / Colors / Bar strip height"] = { "pinno", 184900, "" }, -- 181200
    ["general / Cast bars / Cast bloom opacity"] = { "pinno", 637600, "" }, -- 531300
    ["general / Cast bars / Cast bloom softness (px)"] = { "pinno", 600300, "" }, -- 500200
    ["general / Cast bars / Cast bloom spread (px)"] = { "pinno", 705900, "" }, -- 588200
    ["general / Cast bars / Cast fill opacity"] = { "pinno", 425200, "" }, -- 354300
    ["general / Cast bars / Cast rim opacity"] = { "pinno", 2615800, "" }, -- 2179800
    ["general / Cast bars / Cast rim size (px)"] = { "pinno", 2415200, "" }, -- 2012600
    ["general / Cast bars / Cast shadow X (px)"] = { "pinno", 649800, "" }, -- 541500
    ["general / Cast bars / Cast shadow Y (px)"] = { "pinno", 617200, "" }, -- 514300
    ["general / Cast bars / Cast shadow opacity"] = { "pinno", 642200, "" }, -- 535100
    ["general / Cast bars / Cast shadow softness (px)"] = { "pinno", 597600, "" }, -- 498000
    ["general / Cast bars / Cast shadow spread (px)"] = { "pinno", 705900, "" }, -- 588200
    ["general / Cast bars / Cast time opacity"] = { "pinno", 338800, "" }, -- 282300
    ["general / Cast bars / Cast time size"] = { "pinno", 326400, "" }, -- 272000
    ["general / Cast bars / Cast track opacity"] = { "pinno", 422200, "" }, -- 351800
    ["general / Cast bars / Edge opacity"] = { "pinno", 398200, "" }, -- 331800
    ["general / Cast bars / Edge size (px)"] = { "pinno", 379500, "" }, -- 316200
    ["general / Cast bars / Fault line opacity"] = { "pinno", 356800, "" }, -- 297300
    ["general / Cast bars / Fault line size (px)"] = { "pinno", 440300, "" }, -- 366900
    ["general / Cast bars / Glow opacity"] = { "pinno", 398400, "" }, -- 332000
    ["general / Cast bars / Glow size (px)"] = { "pinno", 385500, "" }, -- 316200
    ["general / Cast bars / Hatch opacity"] = { "pinno", 360900, "" }, -- 300700
    ["general / Cast bars / Hatch spacing (px)"] = { "pinno", 360200, "" }, -- 300100
    ["general / Cast bars / Spell name opacity"] = { "pinno", 342600, "" }, -- 285500
    ["general / Cast bars / Spell name size"] = { "pinno", 326700, "" }, -- 272200
    ["general / Cast bars / Tick opacity"] = { "pinno", 342300, "" }, -- 285200
    ["general / Cast bars / Tick size (px)"] = { "pinno", 323300, "" }, -- 269400

    -- Global appearance's panel sliders (docs/tasks/global-links-panels.yaml), measured 2026-12-23: each held step
    -- draws the preview's meter and experience bar. The measure times 1.2.

    ["general / Panels / Panel background opacity"] = { "pinno", 359000, "" }, -- 299100
    ["general / Panels / Panel border opacity"] = { "pinno", 540100, "" }, -- measured 529500 with the experience bar's text colors, plus 2 percent
    ["general / Panels / Panel border thickness (px)"] = { "pinno", 469200, "" }, -- measured 460000 with the experience bar's text colors, plus 2 percent
    ["general / Panels / Panel shadow opacity"] = { "pinno", 490600, "" }, -- measured 480900 with the experience bar's text colors, plus 2 percent

    -- Its shared text sizes (docs/tasks/global-text.yaml), measured 2026-12-24. The measure times 1.2.

    ["general / Typography / Body size (px)"] = { "pinno", 158400, "" }, -- 132000
    ["general / Typography / Heading size (px)"] = { "pinno", 263700, "" }, -- 219700
    ["general / Typography / Name size (px)"] = { "pinno", 232000, "" }, -- 193300
    ["general / Typography / Number size (px)"] = { "pinno", 161100, "" }, -- 134200

    -- Daylight UI's own on its other tabs. The measure times 1.2.

    ["general / Borders and glow / Bar brightness"] = { "pinno", 222000, "" }, -- 185000
    ["general / Bursts / Burst line opacity"] = { "pinno", 75600, "" }, -- 72000
    ["general / Bursts / Burst line thickness"] = { "pinno", 239100, "" }, -- 227700
    ["general / Bursts / Burst outer line opacity"] = { "pinno", 76000, "" }, -- 72300
    ["general / Bursts / Burst outer line thickness"] = { "pinno", 157500, "" }, -- 150000
    ["general / Bursts / Lettering line opacity"] = { "pinno", 91000, "" }, -- 86600
    ["general / Bursts / Lettering line thickness"] = { "pinno", 90300, "" }, -- 86000
    ["general / Fading / Opacity"] = { "pinno", 2608900, "" }, -- 2174100
    ["general / Scale and motion / UI scale"] = { "pinno", 8700, "release" }, -- 7200

    -- The player frame's page (P4c), measured 2026-12-10. Sliders a switch leaves disabled in the
    -- tour's world (the detached bar's width and fade, the by-health stops) are not dragged.
    -- The live-preview sliders (Power depth, Power border from, the gap, the icons and auras) lay
    -- the Settings Preview out each changed frame; the others commit on release. Power depth and
    -- Power border from repaint the frame in place (Player.PAINT_GROUPS); the gap lays it out.
    -- Remeasured 2026-12-11 with the Cast bar and Swing timer tabs (docs/tasks/player-timing.md):
    -- the gap now also places the cast bar and the swing lanes of the live frame and the preview.
    -- The V2 material's rows (player-v2-health). The player page's budgets are measured with V2 the
    -- default body and its rows on the page; the Porcelain body's own sliders are off in place under
    -- V2 and not dragged. Remeasured 2026-12-12 (pass three): the border is the exact mitered
    -- outline, about a hundred coverage rects on the live frame and the preview each, placed again
    -- for each angle size or thickness; the V2 background and border rows and the text X and Y
    -- preview live (each changed value draws the frame and the preview). Remeasured 2026-12-12
    -- for Study 028: the shadow is on by default, so its X and Y place its pieces again on each
    -- change (255 K); a softness change places the bloom's or shadow's pieces again on the live
    -- frame and the preview, the housing grown by its spread first (432 K). Remeasured 2026-12-13
    -- (docs/tasks/test-cpu-headroom.yaml): Player.Settings fills its store once, so a held frame
    -- that only reads the settings runs about 11.5 K. D8 round 1: a status group's place sizes
    -- the mover's head area and every color is followed by the health texts' opacity (209 K).
    -- D9 removed the automatic ink's planning; the budgets measured with it stay as ceilings. The
    -- bar texts' gradient twins record each text call and repeat it only while Gradient is on.
    -- Remeasured 2026-12-13 for the identity rail (docs/tasks/p1-player-rail.yaml): each layout of
    -- the live frame and the preview lays the rail out (about 6 K each), and each paint checks
    -- whether its name, level or class changed. Ghost wait 215.7 K, text X and Y 267.1 K, the
    -- aura rows 169 to 173 K, the status icons 227 K.
    -- Remeasured 2026-12-14 with the rails layered behind the body (docs/tasks/rail-layered.yaml,
    -- corrections round two): every Player and Target row, here and in RAIL_TEXT_SLIDERS, and
    -- both pages' grips stand at their measure plus 5 percent, or at their earlier budget where
    -- that was lower.
    ["player / Appearance / Angle size (px)"] = { "pinno", 1196000, "" },
    ["player / Appearance / Both middle at %"] = { "pinno", 323000, "" },
    ["player / Appearance / Ghost opacity"] = { "pinno", 251000, "" },
    ["player / Appearance / Ghost wait"] = { "pinno", 233000, "" },
    ["player / Appearance / Vibrancy %"] = { "pinno", 240000, "" },
    ["player / Appearance / Bloom opacity"] = { "pinno", 242000, "" },
    ["player / Appearance / Bloom softness (px)"] = { "pinno", 476400, "" },
    ["player / Appearance / Bloom spread (px)"] = { "pinno", 300000, "" },
    ["player / Appearance / Bloom saturation"] = { "pinno", 241000, "" },
    ["player / Appearance / Shadow opacity"] = { "pinno", 241000, "" },
    ["player / Appearance / Shadow softness (px)"] = { "pinno", 476800, "" },
    ["player / Appearance / Shadow spread (px)"] = { "pinno", 300000, "" },
    ["player / Appearance / Shadow X (px)"] = { "pinno", 289000, "" },
    ["player / Appearance / Shadow Y (px)"] = { "pinno", 285000, "" },
    -- The V2 predictions' opacities (docs/tasks/predict-colors.yaml), measured 2026-12-13 at 53700:
    -- each commits on release and restyles the predictions.
    ["player / Appearance / Incoming heals opacity"] = { "pinno", 14000, "" },
    ["player / Appearance / Your heals opacity"] = { "pinno", 14000, "" },
    ["player / Appearance / Absorbs opacity"] = { "pinno", 14000, "" },
    ["player / Appearance / Overshield opacity"] = { "pinno", 14000, "" },
    ["player / Appearance / Heal absorbs opacity"] = { "pinno", 14000, "" },
    ["player / Appearance / Grain opacity"] = { "pinno", 237000, "" },
    ["player / Appearance / Identity opacity"] = { "pinno", 316000, "" },
    -- The rail's layout and the merged swing rows put this one at 296700 to 299000 (2026-12-13);
    -- its budget from before the rail holds in the rail-off pass.
    ["player / Appearance / Identity weight (px)"] = { "pinno", 319000, "" },
    ["player / Appearance / Border thickness (px)"] = { "pinno", 894000, "" },
    ["player / Appearance / Hit flash thickness (px)"] = { "pinno", 395000, "" },
    ["player / Appearance / Hit flash fade (ms)"] = { "pinno", 219000, "" },
    ["player / Appearance / Heal flash fade (ms)"] = { "pinno", 219000, "" },
    ["player / Appearance / Health fill opacity"] = { "pinno", 13000, "" },
    ["player / Appearance / Border opacity"] = { "pinno", 331000, "" },
    ["player / Appearance / Brightness %"] = { "pinno", 13000, "" },
    ["player / Appearance / Health background opacity"] = { "pinno", 239000, "" },
    -- The power strip on the material (docs/tasks/p1-power.yaml), measured 2026-12-13: E is the
    -- default look, so the Porcelain stops' sliders (Power depth, Power border from, Power border
    -- opacity) are off in place and not dragged. A size change places the strip's soft outlines
    -- or its rim again on the live frame and the preview.
    ["player / Appearance / Power angle size (px)"] = { "pinno", 699000, "" },
    ["player / Appearance / Power well opacity"] = { "pinno", 225000, "" },
    ["player / Appearance / Power vibrancy %"] = { "pinno", 232000, "" },
    ["player / Appearance / Power bloom opacity"] = { "pinno", 228000, "" },
    ["player / Appearance / Power bloom softness (px)"] = { "pinno", 268000, "" },
    ["player / Appearance / Power bloom spread (px)"] = { "pinno", 285000, "" },
    ["player / Appearance / Power bloom saturation"] = { "pinno", 227000, "" },
    ["player / Appearance / Power shadow opacity"] = { "pinno", 227000, "" },
    ["player / Appearance / Power shadow softness (px)"] = { "pinno", 267000, "" },
    ["player / Appearance / Power shadow spread (px)"] = { "pinno", 284000, "" },
    ["player / Appearance / Power shadow X (px)"] = { "pinno", 266000, "" },
    ["player / Appearance / Power shadow Y (px)"] = { "pinno", 250000, "" },
    ["player / Appearance / Power grain opacity"] = { "pinno", 223000, "" },
    ["player / Appearance / Power rim opacity"] = { "pinno", 270000, "" },
    ["player / Appearance / Power rim thickness (px)"] = { "pinno", 556000, "" },
    ["player / Appearance / Power brightness %"] = { "pinno", 13000, "" },
    -- Raised 13000 to 14000 in p3-settings-global review 2 (measured 13100): its source tag's
    -- calibration tests the power look for a secret before comparing it, on each held frame.
    ["player / Appearance / Power opacity"] = { "pinno", 14000, "" },
    ["player / Appearance / Power saturation %"] = { "pinno", 13000, "" },
    ["player / Appearance / Power track opacity"] = { "pinno", 13000, "" },
    ["player / Appearance / Saturation %"] = { "pinno", 13000, "" },
    ["player / Cast bar / Border opacity"] = { "pinno", 13000, "" },
    ["player / Cast bar / Brightness %"] = { "pinno", 13000, "" },
    ["player / Cast bar / Fill opacity"] = { "pinno", 13000, "" },
    ["player / Cast bar / Gap above"] = { "pinno", 13000, "" },
    ["player / Cast bar / Head opacity"] = { "pinno", 13000, "" },
    ["player / Cast bar / Motion strength"] = { "pinno", 13000, "" },
    ["player / Cast bar / Opacity"] = { "pinno", 13000, "" },
    ["player / Cast bar / Saturation %"] = { "pinno", 13000, "" },
    ["player / Cast bar / Signature opacity"] = { "pinno", 13000, "" },
    ["player / Cast bar / Signature reach %"] = { "pinno", 13000, "" },
    ["player / Cast bar / Size"] = { "pinno", 13000, "" },
    ["player / Cast bar / Text opacity"] = { "pinno", 13000, "" },
    ["player / Cast bar / Tracer opacity"] = { "pinno", 13000, "" },
    ["player / Cast bar / Track opacity"] = { "pinno", 13000, "" },
    ["player / Cast bar / X"] = { "pinno", 13000, "" },
    ["player / Cast bar / Y"] = { "pinno", 13000, "" },
    -- The Ivory Pulse rows (docs/tasks/p1-cast.yaml), measured 2026-12-13 at 11900 to 12200.
    ["player / Cast bar / Angle"] = { "pinno", 13000, "" },
    ["player / Cast bar / Bloom opacity"] = { "pinno", 13000, "" },
    ["player / Cast bar / Bloom softness"] = { "pinno", 13000, "" },
    ["player / Cast bar / Bloom spread"] = { "pinno", 13000, "" },
    ["player / Cast bar / Completed hold"] = { "pinno", 13000, "" },
    ["player / Cast bar / Edge opacity"] = { "pinno", 13000, "" },
    ["player / Cast bar / Edge size"] = { "pinno", 13000, "" },
    ["player / Cast bar / Far angle"] = { "pinno", 13000, "" },
    ["player / Cast bar / Fault line opacity"] = { "pinno", 13000, "" },
    ["player / Cast bar / Fault line size"] = { "pinno", 13000, "" },
    ["player / Cast bar / Glow opacity"] = { "pinno", 13000, "" },
    ["player / Cast bar / Glow size"] = { "pinno", 13000, "" },
    ["player / Cast bar / Hatch opacity"] = { "pinno", 13000, "" },
    ["player / Cast bar / Hatch size"] = { "pinno", 13000, "" },
    ["player / Cast bar / Middle stop %"] = { "pinno", 13000, "" },
    ["player / Cast bar / Rim opacity"] = { "pinno", 13000, "" },
    ["player / Cast bar / Rim size"] = { "pinno", 13000, "" },
    ["player / Cast bar / Shadow X"] = { "pinno", 13000, "" },
    ["player / Cast bar / Shadow Y"] = { "pinno", 13000, "" },
    ["player / Cast bar / Shadow opacity"] = { "pinno", 13000, "" },
    ["player / Cast bar / Shadow softness"] = { "pinno", 13000, "" },
    ["player / Cast bar / Shadow spread"] = { "pinno", 13000, "" },
    ["player / Cast bar / Strip opacity"] = { "pinno", 13000, "" },
    ["player / Cast bar / Tick opacity"] = { "pinno", 13000, "" },
    ["player / Cast bar / Tick size"] = { "pinno", 13000, "" },
    ["player / Cast bar / Well opacity"] = { "pinno", 13000, "" },
    ["player / Swing timer / Gap above"] = { "pinno", 13000, "" },
    ["player / Swing timer / Opacity"] = { "pinno", 13000, "" },
    ["player / Swing timer / Size"] = { "pinno", 13000, "" },
    ["player / Swing timer / Text opacity"] = { "pinno", 13000, "" },
    ["player / Swing timer / X"] = { "pinno", 13000, "" },
    ["player / Swing timer / Y"] = { "pinno", 13000, "" },
    -- The joined housing's rows (docs/tasks/p1-swing.yaml), measured 2026-12-13 at 11900 to 12100.
    ["player / Swing timer / Angle"] = { "pinno", 13000, "" },
    ["player / Swing timer / Main hand share %"] = { "pinno", 14000, "" },
    ["player / Swing timer / Split gap"] = { "pinno", 14000, "" },
    ["player / Swing timer / Main hand thickness"] = { "pinno", 13000, "" },
    ["player / Swing timer / Off hand thickness"] = { "pinno", 13000, "" },
    ["player / Swing timer / Ranged thickness"] = { "pinno", 13000, "" },
    ["player / Swing timer / Pigment opacity"] = { "pinno", 13000, "" },
    ["player / Swing timer / Well opacity"] = { "pinno", 13000, "" },
    ["player / Swing timer / Outline opacity"] = { "pinno", 13000, "" },
    ["player / Swing timer / Outline thickness"] = { "pinno", 13000, "" },
    ["player / Swing timer / Seam opacity"] = { "pinno", 14000, "" },
    ["player / Swing timer / Seam thickness"] = { "pinno", 14000, "" },
    ["player / Swing timer / Tick opacity"] = { "pinno", 13000, "" },
    ["player / Swing timer / Tick thickness"] = { "pinno", 13000, "" },
    ["player / Appearance / Text shadow opacity"] = { "pinno", 14000, "" },
    ["player / Appearance / Text shadow X (px)"] = { "pinno", 14000, "" },
    ["player / Appearance / Text shadow Y (px)"] = { "pinno", 14000, "" },
    ["player / Appearance / Darkness"] = { "pinno", 14000, "" },
    ["player / Layout / Width"] = { "pinno", 917200, "" }, -- measured 890500
    ["player / Layout / Health height"] = { "pinno", 676900, "" }, -- measured 657100
    ["player / Layout / Power height"] = { "pinno", 597700, "" }, -- measured 580200
    ["player / Layout / Buff size"] = { "pinno", 187000, "" },
    ["player / Layout / Buff spacing"] = { "pinno", 186000, "" },
    ["player / Layout / Buffs X"] = { "pinno", 183000, "" },
    ["player / Layout / Buffs Y"] = { "pinno", 183000, "" },
    ["player / Layout / Debuff size"] = { "pinno", 186000, "" },
    -- Raised 186000 to 296000 in p3-settings-scale (D13): the wider default window (1248 px) gives
    -- the slider a longer track, so the sweep's drag reaches a fourth value; its frame measures
    -- 244000 (246300 with a druid in cat form). The first three values measure as before (174500).
    ["player / Layout / Debuff spacing"] = { "pinno", 296000, "" },
    ["player / Layout / Debuffs X"] = { "pinno", 183000, "" },
    ["player / Layout / Debuffs Y"] = { "pinno", 183000, "" },
    -- The gap moves the power strip, the cast strip and the swing under V2's row on the live frame
    -- and the preview. Each strip's height snaps apart from its top, so no strip is resized or
    -- repainted on the way (p1-player-assembly corrections, 330 K; the stack is 611 K). The row's
    -- split and the power strip's width commit on release.
    ["player / Layout / Health to power gap"] = { "pinno", 389000, "" },
    ["player / Layout / Gap between cast and power"] = { "pinno", 13000, "" },
    ["player / Layout / Power bar width"] = { "pinno", 14000, "" },
    ["player / Layout / Icon size"] = { "pinno", 245000, "" },
    ["player / Layout / Left group X"] = { "pinno", 245000, "" },
    ["player / Layout / Left group Y"] = { "pinno", 245000, "" },
    ["player / Layout / Right group X"] = { "pinno", 245000, "" },
    ["player / Layout / Right group Y"] = { "pinno", 245000, "" },
    ["player / Layout / Scale %"] = { "pinno", 12000, "" },
    -- The identity rail's sliders (docs/tasks/p1-player-rail.yaml), measured 2026-12-13 at 12700:
    -- each commits on release and lays the frame out.
    ["player / Appearance / Rail height (px)"] = { "pinno", 14000, "" },
    ["player / Appearance / Buff border opacity"] = { "pinno", 14000, "" },
    ["player / Appearance / Dispel and purge rim opacity"] = { "pinno", 14000, "" },
    ["player / Appearance / Aura shadow opacity"] = { "pinno", 14000, "" },
    ["player / Appearance / Aura shadow size (px)"] = { "pinno", 14000, "" },
    ["player / Appearance / Time and stack opacity"] = { "pinno", 14000, "" },
    ["player / Appearance / Expiring from (s)"] = { "pinno", 14000, "" },
    ["player / Appearance / Rail bevel (px)"] = { "pinno", 14000, "" },
    ["player / Appearance / Maximum name width (px)"] = { "pinno", 14000, "" },
    ["player / Appearance / Rail background opacity"] = { "pinno", 14000, "" },
    ["player / Appearance / Rail border opacity"] = { "pinno", 14000, "" },
    ["player / Appearance / Rail border thickness (px)"] = { "pinno", 14000, "" },
    ["player / Appearance / Rail glow opacity"] = { "pinno", 14000, "" },
    ["player / Appearance / Rail glow size (px)"] = { "pinno", 14000, "" },
    ["player / Appearance / Rail glow softness"] = { "pinno", 14000, "" },
    ["player / Appearance / Rail divider opacity"] = { "pinno", 14000, "" },
    ["player / Appearance / Rail divider thickness (px)"] = { "pinno", 14000, "" },
    ["player / Appearance / Rail level size (px)"] = { "pinno", 14000, "" },
    ["player / Appearance / Rail level opacity"] = { "pinno", 14000, "" },
    ["player / Appearance / Rail name size (px)"] = { "pinno", 14000, "" },
    ["player / Appearance / Rail name opacity"] = { "pinno", 14000, "" },
    -- The rails' offsets (docs/tasks/rail-layered.yaml): each commits on release and lays the
    -- rails out.
    ["player / Appearance / Rail X"] = { "pinno", 14000, "" },
    ["player / Appearance / Rail Y"] = { "pinno", 14000, "" },
    ["target / Appearance / Rail X"] = { "pinno", 16000, "" },
    ["target / Appearance / Rail Y"] = { "pinno", 16000, "" },
    ["player / Visibility / Opacity"] = { "pinno", 14000, "" },

    -- The Target's page (docs/tasks/p1-target.yaml): the player page's builders on the target's
    -- instance, measured the same way.
    -- Raised 14000 to 17800 in p3-settings-scale (D13): the kit's larger sizes (Style.KIT) cost
    -- the held frame about 2000 more (12800 to 14800, measured alone with the old and the new kit).
    ["target / Appearance / Absorbs opacity"] = { "pinno", 17800, "" },
    ["target / Appearance / Angle size (px)"] = { "pinno", 1880000, "" },
    ["target / Appearance / Bloom opacity"] = { "pinno", 250000, "" },
    ["target / Appearance / Bloom saturation"] = { "pinno", 250000, "" },
    ["target / Appearance / Bloom softness (px)"] = { "pinno", 477000, "" },
    ["target / Appearance / Bloom spread (px)"] = { "pinno", 310000, "" },
    ["target / Appearance / Border opacity"] = { "pinno", 338000, "" },
    ["target / Appearance / Border thickness (px)"] = { "pinno", 901000, "" },
    ["target / Appearance / Both middle at %"] = { "pinno", 337000, "" },
    ["target / Appearance / Brightness %"] = { "pinno", 13000, "" },
    ["target / Appearance / Crest opacity"] = { "pinno", 16000, "" },
    ["target / Appearance / Crest size (px)"] = { "pinno", 15600, "" },
    ["target / Appearance / Crest box opacity"] = { "pinno", 15600, "" },
    ["target / Appearance / Room beside the crest (px)"] = { "pinno", 15600, "" },
    ["target / Appearance / Ranked line opacity"] = { "pinno", 15600, "" },
    ["target / Appearance / Ranked line size (px)"] = { "pinno", 15600, "" },
    ["target / Appearance / Ghost opacity"] = { "pinno", 258000, "" },
    ["target / Appearance / Ghost wait"] = { "pinno", 239000, "" },
    ["target / Appearance / Grain opacity"] = { "pinno", 245000, "" },
    ["target / Appearance / Heal absorbs opacity"] = { "pinno", 14000, "" },
    ["target / Appearance / Heal flash fade (ms)"] = { "pinno", 228000, "" },
    ["target / Appearance / Health background opacity"] = { "pinno", 249000, "" },
    ["target / Appearance / Health fill opacity"] = { "pinno", 14000, "" },
    ["target / Appearance / Hit flash fade (ms)"] = { "pinno", 228000, "" },
    ["target / Appearance / Hit flash thickness (px)"] = { "pinno", 402000, "" },
    ["target / Appearance / Identity opacity"] = { "pinno", 324000, "" },
    ["target / Appearance / Identity weight (px)"] = { "pinno", 328000, "" },
    ["target / Appearance / Incoming heals opacity"] = { "pinno", 14000, "" },
    ["target / Appearance / Overshield opacity"] = { "pinno", 14000, "" },
    ["target / Appearance / Power angle size (px)"] = { "pinno", 739000, "" },
    ["target / Appearance / Power bloom opacity"] = { "pinno", 234000, "" },
    ["target / Appearance / Power bloom saturation"] = { "pinno", 234000, "" },
    ["target / Appearance / Power bloom softness (px)"] = { "pinno", 273000, "" },
    ["target / Appearance / Power bloom spread (px)"] = { "pinno", 289000, "" },
    ["target / Appearance / Power brightness %"] = { "pinno", 13000, "" },
    ["target / Appearance / Power grain opacity"] = { "pinno", 229000, "" },
    ["target / Appearance / Power opacity"] = { "pinno", 15000, "" },
    ["target / Appearance / Power rim opacity"] = { "pinno", 273000, "" },
    ["target / Appearance / Power rim thickness (px)"] = { "pinno", 564000, "" },
    ["target / Appearance / Power saturation %"] = { "pinno", 13000, "" },
    ["target / Appearance / Power shadow X (px)"] = { "pinno", 275000, "" },
    ["target / Appearance / Power shadow Y (px)"] = { "pinno", 259000, "" },
    ["target / Appearance / Power shadow opacity"] = { "pinno", 236000, "" },
    ["target / Appearance / Power shadow softness (px)"] = { "pinno", 274000, "" },
    ["target / Appearance / Power shadow spread (px)"] = { "pinno", 292000, "" },
    ["target / Appearance / Power track opacity"] = { "pinno", 13000, "" },
    ["target / Appearance / Power vibrancy %"] = { "pinno", 238000, "" },
    ["target / Appearance / Power well opacity"] = { "pinno", 231000, "" },
    ["target / Appearance / Rail background opacity"] = { "pinno", 14000, "" },
    ["target / Appearance / Rail bevel (px)"] = { "pinno", 15000, "" },
    ["target / Appearance / Rail border opacity"] = { "pinno", 16000, "" },
    ["target / Appearance / Rail border thickness (px)"] = { "pinno", 14000, "" },
    ["target / Appearance / Rail divider opacity"] = { "pinno", 14000, "" },
    ["target / Appearance / Rail divider thickness (px)"] = { "pinno", 14000, "" },
    ["target / Appearance / Rail glow opacity"] = { "pinno", 15600, "" },
    ["target / Appearance / Rail glow size (px)"] = { "pinno", 16000, "" },
    ["target / Appearance / Rail glow softness"] = { "pinno", 14000, "" },
    ["target / Appearance / Rail height (px)"] = { "pinno", 15000, "" },
    ["target / Appearance / Buff border opacity"] = { "pinno", 14000, "" },
    ["target / Appearance / Aura halo opacity"] = { "pinno", 14000, "" },
    ["target / Appearance / Dispel and purge rim opacity"] = { "pinno", 14000, "" },
    ["target / Appearance / Aura halo size (px)"] = { "pinno", 14000, "" },
    ["target / Appearance / Aura shadow opacity"] = { "pinno", 14000, "" },
    ["target / Appearance / Aura shadow size (px)"] = { "pinno", 14000, "" },
    ["target / Appearance / Time and stack opacity"] = { "pinno", 14000, "" },
    -- Raised in p3-settings-scale (D13), as Absorbs opacity: 14300 and 15200 with the larger kit.
    ["target / Appearance / Expiring from (s)"] = { "pinno", 17200, "" },
    ["target / Appearance / Rail level opacity"] = { "pinno", 18200, "" },
    ["target / Appearance / Rail level size (px)"] = { "pinno", 15600, "" },
    ["target / Appearance / Rail name opacity"] = { "pinno", 14000, "" },
    ["target / Appearance / Rail name size (px)"] = { "pinno", 15600, "" },
    ["target / Appearance / Maximum name width (px)"] = { "pinno", 15000, "" },
    ["target / Appearance / Saturation %"] = { "pinno", 13000, "" },
    ["target / Appearance / Shadow X (px)"] = { "pinno", 310000, "" },
    ["target / Appearance / Shadow Y (px)"] = { "pinno", 296000, "" },
    ["target / Appearance / Shadow opacity"] = { "pinno", 252000, "" },
    ["target / Appearance / Shadow softness (px)"] = { "pinno", 478000, "" },
    ["target / Appearance / Shadow spread (px)"] = { "pinno", 310000, "" },
    ["target / Appearance / Vibrancy %"] = { "pinno", 246000, "" },
    ["target / Appearance / Your heals opacity"] = { "pinno", 14000, "" },
    ["target / Cast bar / Angle"] = { "pinno", 14600, "" },
    ["target / Cast bar / Bloom opacity"] = { "pinno", 13000, "" },
    ["target / Cast bar / Bloom softness"] = { "pinno", 13000, "" },
    ["target / Cast bar / Bloom spread"] = { "pinno", 14800, "" },
    ["target / Cast bar / Border opacity"] = { "pinno", 14000, "" },
    ["target / Cast bar / Brightness %"] = { "pinno", 14000, "" },
    ["target / Cast bar / Completed hold"] = { "pinno", 13000, "" },
    ["target / Cast bar / Edge opacity"] = { "pinno", 13000, "" },
    ["target / Cast bar / Edge size"] = { "pinno", 13000, "" },
    ["target / Cast bar / Far angle"] = { "pinno", 13000, "" },
    ["target / Cast bar / Fault line opacity"] = { "pinno", 13000, "" },
    ["target / Cast bar / Fault line size"] = { "pinno", 14800, "" },
    ["target / Cast bar / Fill opacity"] = { "pinno", 13000, "" },
    ["target / Cast bar / Gap above"] = { "pinno", 13000, "" },
    ["target / Cast bar / Glow opacity"] = { "pinno", 13000, "" },
    ["target / Cast bar / Glow size"] = { "pinno", 14800, "" },
    ["target / Cast bar / Hatch opacity"] = { "pinno", 13000, "" },
    ["target / Cast bar / Hatch size"] = { "pinno", 14800, "" },
    ["target / Cast bar / Head opacity"] = { "pinno", 13000, "" },
    ["target / Cast bar / Middle stop %"] = { "pinno", 13000, "" },
    ["target / Cast bar / Motion strength"] = { "pinno", 13000, "" },
    ["target / Cast bar / Opacity"] = { "pinno", 13000, "" },
    ["target / Cast bar / Rim opacity"] = { "pinno", 14800, "" },
    ["target / Cast bar / Rim size"] = { "pinno", 14800, "" },
    ["target / Cast bar / Saturation %"] = { "pinno", 13000, "" },
    ["target / Cast bar / Shadow X"] = { "pinno", 13000, "" },
    ["target / Cast bar / Shadow Y"] = { "pinno", 14800, "" },
    ["target / Cast bar / Shadow opacity"] = { "pinno", 13000, "" },
    ["target / Cast bar / Shadow softness"] = { "pinno", 13000, "" },
    ["target / Cast bar / Shadow spread"] = { "pinno", 13000, "" },
    ["target / Cast bar / Signature opacity"] = { "pinno", 13000, "" },
    ["target / Cast bar / Signature reach %"] = { "pinno", 14600, "" },
    ["target / Cast bar / Size"] = { "pinno", 14000, "" },
    ["target / Cast bar / Strip opacity"] = { "pinno", 13000, "" },
    ["target / Cast bar / Text opacity"] = { "pinno", 13000, "" },
    ["target / Cast bar / Tick opacity"] = { "pinno", 13000, "" },
    ["target / Cast bar / Tick size"] = { "pinno", 14600, "" },
    ["target / Cast bar / Tracer opacity"] = { "pinno", 14600, "" },
    ["target / Cast bar / Track opacity"] = { "pinno", 13000, "" },
    ["target / Cast bar / Well opacity"] = { "pinno", 14600, "" },
    ["target / Cast bar / X"] = { "pinno", 14000, "" },
    ["target / Cast bar / Y"] = { "pinno", 14000, "" },
    ["target / Layout / Buff size"] = { "pinno", 196000, "" },
    ["target / Layout / Buff spacing"] = { "pinno", 198000, "" },
    ["target / Layout / Buffs X"] = { "pinno", 195000, "" },
    ["target / Layout / Buffs Y"] = { "pinno", 195000, "" },
    ["target / Layout / Debuff size"] = { "pinno", 203000, "" },
    ["target / Layout / Debuff spacing"] = { "pinno", 201000, "" },
    ["target / Layout / Debuffs X"] = { "pinno", 194000, "" },
    ["target / Layout / Debuffs Y"] = { "pinno", 194000, "" },
    ["target / Layout / Gap between cast and power"] = { "pinno", 14000, "" },
    ["target / Layout / Health to power gap"] = { "pinno", 341000, "" },
    ["target / Layout / Icon size"] = { "pinno", 251000, "" },
    ["target / Layout / Leader icon X"] = { "pinno", 251000, "" },
    ["target / Layout / Leader icon Y"] = { "pinno", 251000, "" },
    ["target / Layout / Power bar width"] = { "pinno", 15000, "" },
    ["target / Layout / PvP icon X"] = { "pinno", 251000, "" },
    ["target / Layout / PvP icon Y"] = { "pinno", 250000, "" },
    ["target / Layout / Scale %"] = { "pinno", 12000, "" },
    ["target / Visibility / Opacity"] = { "pinno", 14000, "" },
}

-- Sliders that take input only on the xp bar's classic look, swept with the bar on it (Fill
-- strength reaches only Material C). Rows as in SLIDERS.
local CLASSIC_SLIDERS = {
    ["xp / Appearance / Fill strength"] = { "pinno", 59000, "" },
}

-- Those that take input only on the look the experience bar had before the comic one, swept with the bar on it.
local CURRENT_SLIDERS = {
    ["xp / Appearance / Bloom opacity"] = { "pinno", 71000, "" },
    ["xp / Appearance / Bloom softness"] = { "pinno", 42200, "" },
    ["xp / Appearance / Bloom spread"] = { "pinno", 42100, "" },
    ["xp / Appearance / Shadow softness"] = { "pinno", 88000, "" },
}

-- Those of the data bar in Daylight UI's look, with the slanted line on.
local DATABAR_SLIDERS = {
    ["databar / Bar / Data bar slant angle"] = { "daylight", 2367000, "" },
}
for _, name in ipairs({ "Data bar line thickness", "Data bar line opacity", "Slanted end length" }) do
    DATABAR_SLIDERS["databar / Line and border / " .. name] = { "pinno", 545000, "" }
end

-- Sliders that take input only on the chat window's header band look (ChatPanel "tonal"), swept
-- with the window on it. Rows as in SLIDERS.
local TONAL_CHAT_SLIDERS = {
    ["chat / Appearance / Primary reach"] = { "pinno", 93100, "" },
    ["chat / Appearance / Window border opacity"] = { "pinno", 100000, "" },
    ["chat / Appearance / Secondary reach"] = { "pinno", 93000, "" },
    ["chat / Appearance / Primary corner length"] = { "pinno", 93000, "" },
    ["chat / Appearance / Secondary corner length"] = { "pinno", 111500, "" }, -- measured 106100 with the typing field
    ["chat / Appearance / Primary corner weight"] = { "pinno", 114600, "" }, -- measured 109100 with the typing field
    ["chat / Appearance / Secondary corner weight"] = { "pinno", 114500, "" }, -- measured 109000 with the typing field
    ["chat / Appearance / Overall"] = { "pinno", 90300, "" },
    ["chat / Appearance / Background"] = { "pinno", 89300, "" },
    ["chat / Appearance / Supporting"] = { "pinno", 89400, "" },
    ["chat / Appearance / Accents"] = { "pinno", 108200, "" }, -- measured 103000 with the typing field
}

-- Party's sliders update the readout while held and change the secure layout once
-- on release. Each measured 11200 instructions in the worst held frame.
local PARTY_SLIDERS = {
    General = { "Width", "Body height", "Right angle cut", "Rail height", "Power height", "Power gap", "Member spacing" },
    Health = { "Fill opacity (%)", "Stripe opacity (%)", "Stripe spacing", "Well opacity (%)", "Line opacity (%)",
        "Line thickness", "Text opacity (%)", "Text size", "Inset from end", "Vertical offset",
        "Text shadow opacity (%)", "Text shadow X", "Text shadow Y", "Darkness (%)" },
    Edges = { "Rim opacity (%)", "Thickness", "Bloom opacity (%)", "Bloom softness", "Spread", "Shadow opacity (%)",
        "Shadow softness", "Drop" },
    States = { "Word opacity (%)", "Word size", "Power fill opacity (%)", "Dead fill opacity (%)",
        "Ghost fill opacity (%)", "Offline fill opacity (%)", "Line opacity (%)", "Line thickness", "Distance from body",
        "Outline opacity (%)", "Outline thickness", "Outline distance" },
    Rail = { "Well opacity (%)", "Rim opacity (%)", "Rim thickness", "Level opacity (%)", "Level size",
        "Divider opacity (%)", "Divider thickness", "Name opacity (%)", "Name size" },
    Power = { "Fill opacity (%)", "Well opacity (%)", "Rim opacity (%)", "Thickness" },
    Cast = { "Height", "Gap", "End cut", "Tail cut", "Middle stop (%)", "Fill opacity (%)", "Well opacity (%)",
        "Hold (seconds)", "Rim opacity (%)", "Rim width", "Leading glow opacity (%)", "Leading glow width",
        "Leading edge opacity (%)", "Leading edge width", "Bloom opacity (%)", "Bloom softness", "Bloom spread",
        "Shadow opacity (%)", "Shadow softness", "Shadow spread", "X offset", "Y offset", "Stripe opacity (%)",
        "Stripe spacing", "Line opacity (%)", "Line thickness", "Tick opacity (%)", "Tick width",
        "Spell opacity (%)", "Spell size", "Time opacity (%)", "Time size" },
    Prediction = { "Incoming heals opacity (%)", "Your heals opacity (%)", "Absorbs opacity (%)", "Overshield opacity (%)",
        "Heal absorbs opacity (%)" },
    -- p2-group-auras: the icon look's opacities and sizes.
    Auras = { "Buff count", "Debuff count", "Icon size", "Row opacity (%)", "Gap", "Well opacity (%)",
        "Icon count", "Icon opacity (%)", "Gap after rows", "Icon spacing", "X offset", "Y offset",
        "Buff outline opacity (%)", "Buff outline size", "Backing opacity (%)", "Backing size",
        "Shadow opacity (%)", "Shadow spread",
        "Shadow drop", "Time and stack text opacity (%)", "Buff time size", "Debuff time size", "Stack size",
    },
    Dispel = { "Square size", "Square opacity (%)", "Rim opacity (%)", "Rim thickness", "Height", "Highlight opacity (%)" },
}
for tab, names in pairs(PARTY_SLIDERS) do
    for _, name in ipairs(names) do SLIDERS["party / " .. tab .. " / " .. name] = { "pinno", 14000, "" } end
end

-- Raid's sliders follow Party's: the readout while held, the forty secure buttons once on release.
local RAID_SLIDERS = {
    General = { "Groups shown", "Width", "Height", "Right angle cut", "Power height", "Member spacing",
        "Group spacing" },
    Health = { "Fill opacity (%)", "Stripe opacity (%)", "Stripe spacing", "Well opacity (%)", "Line opacity (%)",
        "Line thickness" },
    Edges = { "Rim opacity (%)", "Thickness", "Bloom opacity (%)", "Bloom softness", "Spread", "Shadow opacity (%)",
        "Shadow softness", "Drop" },
    Text = { "Name opacity (%)", "Name size", "Percent opacity (%)", "Percent size", "Name shadow opacity (%)",
        "Name shadow X", "Name shadow Y", "Percent shadow opacity (%)", "Percent shadow X", "Percent shadow Y",
        "Name darkness (%)", "Percent darkness (%)" },
    Power = { "Fill opacity (%)", "Well opacity (%)" },
    -- R2: every new layer's opacity and size, measured at 11200 like the rest.
    States = { "Word opacity (%)", "Word size", "Power fill opacity (%)", "Dead fill opacity (%)",
        "Ghost fill opacity (%)", "Offline fill opacity (%)", "Line opacity (%)", "Line thickness",
        "Distance from edge", "Outline opacity (%)", "Outline thickness", "Outline distance" },
    Prediction = { "Incoming heals opacity (%)", "Your heals opacity (%)", "Absorbs opacity (%)",
        "Overshield opacity (%)", "Heal absorbs opacity (%)" },
    Auras = { "Buff count", "Debuff count", "Icon size", "Row opacity (%)", "X offset", "Y offset", "Gap",
        "Well opacity (%)", "Icon count", "Icon opacity (%)", "Gap after rows", "Icon spacing",
        "Buff outline opacity (%)", "Buff outline size", "Backing opacity (%)", "Backing size",
        "Shadow opacity (%)", "Shadow spread",
        "Shadow drop", "Time and stack text opacity (%)", "Buff time size", "Debuff time size", "Stack size",
    },
    Dispel = { "Square size", "Square opacity (%)", "Rim opacity (%)", "Rim thickness", "Height",
        "Highlight opacity (%)" },
}
for tab, names in pairs(RAID_SLIDERS) do
    for _, name in ipairs(names) do SLIDERS["raid / " .. tab .. " / " .. name] = { "pinno", 14000, "" } end
end

-- The target of target's sliders (docs/tasks/p1-tot.yaml): its own page, alone in file n, since
-- its poll and range drivers run in every frame of a world that turns it on.
local TOT_SLIDERS = {
    General = { "Width (px)", "Height (px)", "Scale %", "X from target (px)", "Y below target's top (px)" },
    Health = { "Health fill opacity (%)", "Angle size (px)", "Both middle at %", "Vibrancy %", "Bloom opacity",
        "Bloom softness (px)",
        "Bloom spread (px)", "Bloom saturation", "Shadow opacity", "Shadow softness (px)", "Shadow spread (px)",
        "Shadow X (px)", "Shadow Y (px)", "Grain opacity", "Identity opacity", "Identity weight (px)",
        "Border opacity", "Border thickness (px)", "Health background opacity", "Hatch opacity (%)",
        "Hatch spacing (px)" },
    Rail = { "Rail height (px)", "Rail bevel (px)", "Rail X", "Rail Y", "Maximum name width (px)",
        "Rail background opacity (%)", "Rail border opacity (%)", "Rail border thickness (px)", "Rail glow opacity (%)",
        "Rail glow size (px)", "Rail glow softness", "Rail name opacity (%)", "Rail name size (px)" },
    Text = { "Name opacity (%)", "Name size (px)", "Percent opacity (%)", "Percent size (px)", "Caption opacity (%)",
        "Caption size (px)", "Name shadow opacity (%)", "Name shadow X (px)", "Name shadow Y (px)",
        "Percent shadow opacity (%)", "Percent shadow X (px)", "Percent shadow Y (px)", "Name darkness (%)",
        "Percent darkness (%)" },
    Power = { "Power height (px)", "Power gap (px)", "Power fill opacity (%)", "Power background opacity (%)",
        "Power border opacity (%)", "Power border thickness (px)", "Power value opacity (%)", "Power value size (px)" },
    Predictions = { "Incoming heals opacity", "Your heals opacity", "Absorbs opacity", "Overshield opacity",
        "Heal absorbs opacity" },
}
-- Measured in file n with the target of target on, plus about a fifth. The bloom, hatch and rail
-- rows were measured again on 042-A B (docs/tasks/p2-secondary.yaml).
local TOT_BUDGET = {
    ["Width (px)"] = 377000,
    ["Height (px)"] = 624000,
    ["Scale %"] = 21500,
    ["X from target (px)"] = 182000,
    ["Y below target's top (px)"] = 180000,
    ["Health fill opacity (%)"] = 175000,
    ["Angle size (px)"] = 548000,
    ["Both middle at %"] = 161000,
    ["Health background opacity"] = 99000,
    ["Vibrancy %"] = 99000,
    ["Bloom opacity"] = 161500,
    ["Bloom softness (px)"] = 117000,
    ["Bloom spread (px)"] = 127000,
    ["Bloom saturation"] = 100000,
    ["Shadow opacity"] = 101000,
    ["Shadow softness (px)"] = 116000,
    ["Shadow spread (px)"] = 120000,
    ["Shadow X (px)"] = 123000,
    ["Shadow Y (px)"] = 118000,
    ["Grain opacity"] = 90000,
    ["Identity opacity"] = 133000,
    ["Identity weight (px)"] = 133000,
    ["Border opacity"] = 138000,
    ["Border thickness (px)"] = 389000,
    ["Name opacity (%)"] = 157000,
    ["Name size (px)"] = 172000,
    ["Percent opacity (%)"] = 172000,
    ["Percent size (px)"] = 174500,
    ["Caption opacity (%)"] = 149000,
    ["Caption size (px)"] = 180500,
    ["Hatch opacity (%)"] = 170000,
    ["Hatch spacing (px)"] = 178000,
    ["Rail height (px)"] = 370000,
    ["Rail bevel (px)"] = 413000,
    ["Rail X"] = 30500,
    ["Rail Y"] = 30500,
    ["Maximum name width (px)"] = 169000,
    ["Rail background opacity (%)"] = 162000,
    ["Rail border opacity (%)"] = 193000,
    ["Rail border thickness (px)"] = 413000,
    ["Rail glow opacity (%)"] = 160000,
    ["Rail glow size (px)"] = 161000,
    ["Rail glow softness"] = 161000,
    ["Rail name opacity (%)"] = 162000,
    ["Rail name size (px)"] = 172000,
    ["Power background opacity (%)"] = 84000,
    ["Power border opacity (%)"] = 85500,
    ["Power border thickness (px)"] = 84000,
    ["Power fill opacity (%)"] = 86000,
    ["Power gap (px)"] = 164500,
    ["Power height (px)"] = 172000,
    ["Power value opacity (%)"] = 164500,
    ["Power value size (px)"] = 180000,
    ["Absorbs opacity"] = 31000,
    ["Heal absorbs opacity"] = 30500,
    ["Incoming heals opacity"] = 31000,
    ["Overshield opacity"] = 29000,
    ["Your heals opacity"] = 31000,
    ["Name shadow opacity (%)"] = 180000,
    ["Name shadow X (px)"] = 180000,
    ["Name shadow Y (px)"] = 180000,
    ["Percent shadow opacity (%)"] = 180000,
    ["Percent shadow X (px)"] = 180000,
    ["Percent shadow Y (px)"] = 180000,
    ["Name darkness (%)"] = 180000,
    ["Percent darkness (%)"] = 180000,
}
for tab, names in pairs(TOT_SLIDERS) do
    for _, name in ipairs(names) do
        SLIDERS["targettarget / " .. tab .. " / " .. name] = { "pinno", TOT_BUDGET[name], "" }
    end
end

-- The focus's sliders (docs/tasks/p2-secondary.yaml): its own page, alone in file o, measured
-- there with the focus on, plus about a fifth.
local FOCUS_SLIDERS = {
    ["focus / Cast bar / Angle"] = { "pinno", 16000, "" },
    ["focus / Cast bar / Bloom opacity"] = { "pinno", 15000, "" },
    ["focus / Cast bar / Bloom softness"] = { "pinno", 15000, "" },
    ["focus / Cast bar / Bloom spread"] = { "pinno", 16500, "" },
    ["focus / Cast bar / Border opacity"] = { "pinno", 16000, "" },
    ["focus / Cast bar / Brightness %"] = { "pinno", 16000, "" },
    ["focus / Cast bar / Completed hold"] = { "pinno", 15000, "" },
    ["focus / Cast bar / Edge opacity"] = { "pinno", 15000, "" },
    ["focus / Cast bar / Edge size"] = { "pinno", 15000, "" },
    ["focus / Cast bar / Far angle"] = { "pinno", 14500, "" },
    ["focus / Cast bar / Fault line opacity"] = { "pinno", 15000, "" },
    ["focus / Cast bar / Fault line size"] = { "pinno", 16500, "" },
    ["focus / Cast bar / Fill opacity"] = { "pinno", 14500, "" },
    ["focus / Cast bar / Gap above"] = { "pinno", 14500, "" },
    ["focus / Cast bar / Glow opacity"] = { "pinno", 15000, "" },
    ["focus / Cast bar / Glow size"] = { "pinno", 16500, "" },
    ["focus / Cast bar / Hatch opacity"] = { "pinno", 15000, "" },
    ["focus / Cast bar / Hatch size"] = { "pinno", 16500, "" },
    ["focus / Cast bar / Head opacity"] = { "pinno", 14500, "" },
    ["focus / Cast bar / Middle stop %"] = { "pinno", 14500, "" },
    ["focus / Cast bar / Motion strength"] = { "pinno", 14500, "" },
    ["focus / Cast bar / Opacity"] = { "pinno", 14000, "" },
    ["focus / Cast bar / Rim opacity"] = { "pinno", 16500, "" },
    ["focus / Cast bar / Rim size"] = { "pinno", 16500, "" },
    ["focus / Cast bar / Saturation %"] = { "pinno", 14500, "" },
    ["focus / Cast bar / Shadow X"] = { "pinno", 15000, "" },
    ["focus / Cast bar / Shadow Y"] = { "pinno", 16500, "" },
    ["focus / Cast bar / Shadow opacity"] = { "pinno", 15000, "" },
    ["focus / Cast bar / Shadow softness"] = { "pinno", 15000, "" },
    ["focus / Cast bar / Shadow spread"] = { "pinno", 15000, "" },
    ["focus / Cast bar / Signature opacity"] = { "pinno", 14500, "" },
    ["focus / Cast bar / Signature reach %"] = { "pinno", 16000, "" },
    ["focus / Cast bar / Size"] = { "pinno", 16000, "" },
    ["focus / Cast bar / Strip opacity"] = { "pinno", 14500, "" },
    ["focus / Cast bar / Text opacity"] = { "pinno", 14500, "" },
    ["focus / Cast bar / Tick opacity"] = { "pinno", 14500, "" },
    ["focus / Cast bar / Tick size"] = { "pinno", 16000, "" },
    ["focus / Cast bar / Tracer opacity"] = { "pinno", 16000, "" },
    ["focus / Cast bar / Track opacity"] = { "pinno", 14500, "" },
    ["focus / Cast bar / Well opacity"] = { "pinno", 16000, "" },
    ["focus / Cast bar / X"] = { "pinno", 16000, "" },
    ["focus / Cast bar / Y"] = { "pinno", 16000, "" },
    ["focus / General / Height (px)"] = { "pinno", 662500, "" },
    ["focus / General / Scale %"] = { "pinno", 14000, "" },
    ["focus / General / Width (px)"] = { "pinno", 521500, "" },
    ["focus / Health / Angle size (px)"] = { "pinno", 666000, "" },
    ["focus / Health / Bloom opacity"] = { "pinno", 167000, "" },
    ["focus / Health / Bloom saturation"] = { "pinno", 103500, "" },
    ["focus / Health / Bloom softness (px)"] = { "pinno", 129000, "" },
    ["focus / Health / Bloom spread (px)"] = { "pinno", 132500, "" },
    ["focus / Health / Border opacity"] = { "pinno", 147500, "" },
    ["focus / Health / Border thickness (px)"] = { "pinno", 501000, "" },
    ["focus / Health / Both middle at %"] = { "pinno", 177000, "" },
    ["focus / Health / Ghost opacity"] = { "pinno", 108000, "" },
    ["focus / Health / Ghost wait"] = { "pinno", 102000, "" },
    ["focus / Health / Grain opacity"] = { "pinno", 94000, "" },
    ["focus / Health / Hatch opacity (%)"] = { "pinno", 176500, "" },
    ["focus / Health / Hatch spacing (px)"] = { "pinno", 174500, "" },
    ["focus / Health / Heal flash fade (ms)"] = { "pinno", 93000, "" },
    ["focus / Health / Health background opacity"] = { "pinno", 103000, "" },
    ["focus / Health / Health fill opacity (%)"] = { "pinno", 177500, "" },
    ["focus / Health / Hit flash fade (ms)"] = { "pinno", 93000, "" },
    ["focus / Health / Hit flash thickness (px)"] = { "pinno", 157000, "" },
    ["focus / Health / Identity opacity"] = { "pinno", 137000, "" },
    ["focus / Health / Identity weight (px)"] = { "pinno", 138500, "" },
    ["focus / Health / Shadow X (px)"] = { "pinno", 128000, "" },
    ["focus / Health / Shadow Y (px)"] = { "pinno", 128000, "" },
    ["focus / Health / Shadow opacity"] = { "pinno", 103500, "" },
    ["focus / Health / Shadow softness (px)"] = { "pinno", 129000, "" },
    ["focus / Health / Shadow spread (px)"] = { "pinno", 134000, "" },
    ["focus / Health / Vibrancy %"] = { "pinno", 105000, "" },
    ["focus / Power / Power background opacity (%)"] = { "pinno", 97000, "" },
    ["focus / Power / Power border opacity (%)"] = { "pinno", 104000, "" },
    ["focus / Power / Power border thickness (px)"] = { "pinno", 125000, "" },
    ["focus / Power / Power fill opacity (%)"] = { "pinno", 96000, "" },
    ["focus / Power / Power gap (px)"] = { "pinno", 198000, "" },
    ["focus / Power / Power height (px)"] = { "pinno", 249000, "" },
    ["focus / Power / Power value opacity (%)"] = { "pinno", 169500, "" },
    ["focus / Power / Power value size (px)"] = { "pinno", 169500, "" },
    ["focus / Predictions / Absorbs opacity"] = { "pinno", 29000, "" },
    ["focus / Predictions / Heal absorbs opacity"] = { "pinno", 29000, "" },
    ["focus / Predictions / Incoming heals opacity"] = { "pinno", 29500, "" },
    ["focus / Predictions / Overshield opacity"] = { "pinno", 31000, "" },
    ["focus / Predictions / Your heals opacity"] = { "pinno", 31000, "" },
    ["focus / Threat / Threat offset (px)"] = { "pinno", 98000, "" },
    ["focus / Threat / Threat opacity (%)"] = { "pinno", 17000, "" },
    ["focus / Threat / Threat thickness (px)"] = { "pinno", 100000, "" },
    ["focus / Rail / Rail X"] = { "pinno", 30500, "" },
    ["focus / Rail / Rail Y"] = { "pinno", 30500, "" },
    ["focus / Rail / Rail background opacity (%)"] = { "pinno", 168000, "" },
    ["focus / Rail / Rail bevel (px)"] = { "pinno", 419500, "" },
    ["focus / Rail / Rail border opacity (%)"] = { "pinno", 199000, "" },
    ["focus / Rail / Rail border thickness (px)"] = { "pinno", 419500, "" },
    ["focus / Rail / Rail glow opacity (%)"] = { "pinno", 168000, "" },
    ["focus / Rail / Rail glow size (px)"] = { "pinno", 168000, "" },
    ["focus / Rail / Rail glow softness"] = { "pinno", 167500, "" },
    ["focus / Rail / Rail height (px)"] = { "pinno", 374500, "" },
    ["focus / Rail / Rail name opacity (%)"] = { "pinno", 167500, "" },
    ["focus / Rail / Rail name size (px)"] = { "pinno", 170500, "" },
    ["focus / Rail / Maximum name width (px)"] = { "pinno", 168500, "" },
    ["focus / Text / Name opacity (%)"] = { "pinno", 165000, "" },
    ["focus / Text / Name size (px)"] = { "pinno", 166500, "" },
    ["focus / Text / Percent opacity (%)"] = { "pinno", 165500, "" },
    ["focus / Text / Percent size (px)"] = { "pinno", 174500, "" },
    ["focus / Text / Name shadow opacity (%)"] = { "pinno", 180000, "" },
    ["focus / Text / Name shadow X (px)"] = { "pinno", 180000, "" },
    ["focus / Text / Name shadow Y (px)"] = { "pinno", 180000, "" },
    ["focus / Text / Percent shadow opacity (%)"] = { "pinno", 180000, "" },
    ["focus / Text / Percent shadow X (px)"] = { "pinno", 180000, "" },
    ["focus / Text / Percent shadow Y (px)"] = { "pinno", 180000, "" },
    ["focus / Text / Name darkness (%)"] = { "pinno", 180000, "" },
    ["focus / Text / Percent darkness (%)"] = { "pinno", 180000, "" },
}
for name, row in pairs(FOCUS_SLIDERS) do SLIDERS[name] = row end

-- The pet's sliders (docs/tasks/p2-secondary.yaml): its own page, alone in file p, measured
-- there with the pet on, plus about a fifth. Hit flash thickness lowered 2026-12-18 (p3-window-reach
-- review 3): its held frame makes new strips, which Render.Execute now sets up once (128000).
-- The same review lowered, for the same reason, a measured value plus a fifth each: meters Row
-- spacing 208100, xp Bloom opacity 106500, threat Primary corner length 123900 (122900 on the
-- old look) and Row spacing 128400, plates Bloom size and Name size 83800, target of target Bloom
-- opacity 134400, focus Bloom opacity 139300, Hit flash thickness 130600, Threat offset 81700
-- and Threat thickness 83100.
local PET_SLIDERS = {

    -- Height lowered 463500 to 274000 at the merge with p3-settings-global (2026-12-18): the
    -- combined code measures 228300. Measured plus about a fifth.
    ["pet / General / Height (px)"] = { "pinno", 274000, "" },
    ["pet / General / Scale %"] = { "pinno", 14000, "" },
    ["pet / General / Width (px)"] = { "pinno", 393500, "" },
    ["pet / Power / Power value opacity (%)"] = { "pinno", 154000, "" },
    ["pet / Power / Power value size (px)"] = { "pinno", 154000, "" },
    ["pet / Predictions / Absorbs opacity"] = { "pinno", 29000, "" },
    ["pet / Predictions / Heal absorbs opacity"] = { "pinno", 29000, "" },
    ["pet / Predictions / Incoming heals opacity"] = { "pinno", 29500, "" },
    ["pet / Predictions / Overshield opacity"] = { "pinno", 29000, "" },
    ["pet / Predictions / Your heals opacity"] = { "pinno", 29500, "" },
    ["pet / Happiness / Happiness X"] = { "pinno", 150000, "" },
    ["pet / Happiness / Happiness Y"] = { "pinno", 150000, "" },
    ["pet / Happiness / Happiness gap (px)"] = { "pinno", 150000, "" },
    ["pet / Happiness / Happiness opacity (%)"] = { "pinno", 150000, "" },
    ["pet / Happiness / Happiness size (px)"] = { "pinno", 150500, "" },
    ["pet / Health / Angle size (px)"] = { "pinno", 575000, "" },
    ["pet / Health / Bloom opacity"] = { "pinno", 100000, "" },
    ["pet / Health / Bloom saturation"] = { "pinno", 100000, "" },
    ["pet / Health / Bloom softness (px)"] = { "pinno", 121000, "" },
    ["pet / Health / Bloom spread (px)"] = { "pinno", 125000, "" },
    ["pet / Health / Border opacity"] = { "pinno", 103500, "" },
    ["pet / Health / Border thickness (px)"] = { "pinno", 156300, "" }, -- measured 149100 with every unit frame linked to Global appearance, was 145000
    ["pet / Health / Both middle at %"] = { "pinno", 162000, "" },
    ["pet / Health / Ghost opacity"] = { "pinno", 106000, "" },
    ["pet / Health / Ghost wait"] = { "pinno", 99500, "" },
    ["pet / Health / Grain opacity"] = { "pinno", 90000, "" },
    ["pet / Health / Hatch opacity (%)"] = { "pinno", 160000, "" },
    ["pet / Health / Hatch spacing (px)"] = { "pinno", 160000, "" },
    ["pet / Health / Heal flash fade (ms)"] = { "pinno", 89000, "" },
    ["pet / Health / Health background opacity"] = { "pinno", 98500, "" },
    ["pet / Health / Health fill opacity (%)"] = { "pinno", 162000, "" },
    ["pet / Health / Hit flash fade (ms)"] = { "pinno", 89000, "" },
    ["pet / Health / Hit flash thickness (px)"] = { "pinno", 154000, "" },
    ["pet / Health / Identity opacity"] = { "pinno", 104000, "" },
    ["pet / Health / Identity weight (px)"] = { "pinno", 104000, "" },
    ["pet / Health / Shadow X (px)"] = { "pinno", 123000, "" },
    ["pet / Health / Shadow Y (px)"] = { "pinno", 121000, "" },
    ["pet / Health / Shadow opacity"] = { "pinno", 98500, "" },
    ["pet / Health / Shadow softness (px)"] = { "pinno", 119500, "" },
    ["pet / Health / Shadow spread (px)"] = { "pinno", 123500, "" },
    ["pet / Health / Vibrancy %"] = { "pinno", 100500, "" },
    ["pet / Power / Power background opacity (%)"] = { "pinno", 93000, "" },
    ["pet / Power / Power border opacity (%)"] = { "pinno", 99500, "" },
    ["pet / Power / Power border thickness (px)"] = { "pinno", 122000, "" },
    ["pet / Power / Power fill opacity (%)"] = { "pinno", 93000, "" },
    ["pet / Power / Power gap (px)"] = { "pinno", 180500, "" },
    ["pet / Power / Power height (px)"] = { "pinno", 231500, "" },
    ["pet / Text / Name opacity (%)"] = { "pinno", 152000, "" },
    ["pet / Text / Name size (px)"] = { "pinno", 151500, "" },
    ["pet / Text / Percent opacity (%)"] = { "pinno", 152500, "" },
    ["pet / Text / Percent size (px)"] = { "pinno", 159500, "" },
    ["pet / Text / Name shadow opacity (%)"] = { "pinno", 165000, "" },
    ["pet / Text / Name shadow X (px)"] = { "pinno", 165000, "" },
    ["pet / Text / Name shadow Y (px)"] = { "pinno", 165000, "" },
    ["pet / Text / Percent shadow opacity (%)"] = { "pinno", 165000, "" },
    ["pet / Text / Percent shadow X (px)"] = { "pinno", 165000, "" },
    ["pet / Text / Percent shadow Y (px)"] = { "pinno", 165000, "" },
    ["pet / Text / Name darkness (%)"] = { "pinno", 165000, "" },
    ["pet / Text / Percent darkness (%)"] = { "pinno", 165000, "" },
}
for name, row in pairs(PET_SLIDERS) do SLIDERS[name] = row end

-- The PvP frames' sliders and their portraits' (docs/tasks/lane-look-pvp.yaml): three live frames and two in the preview, each
-- row measured plus a fifth.
local ARENA_SLIDERS = {
    ["arena / General / Gap between frames (px)"] = { "pinno", 931500, "" },
    ["arena / General / Height (px)"] = { "pinno", 3427400, "" },
    ["arena / General / Scale %"] = { "pinno", 4067000, "" },
    ["arena / General / Width (px)"] = { "pinno", 3085400, "" },
    ["arena / Health / Angle size (px)"] = { "pinno", 3034000, "" },
    ["arena / Health / Bloom opacity"] = { "pinno", 624500, "" },
    ["arena / Health / Bloom saturation"] = { "pinno", 421400, "" },
    ["arena / Health / Bloom softness (px)"] = { "pinno", 590600, "" },
    ["arena / Health / Bloom spread (px)"] = { "pinno", 617900, "" },
    ["arena / Health / Border opacity"] = { "pinno", 2169200, "" },
    ["arena / Health / Border thickness (px)"] = { "pinno", 2082000, "" },
    ["arena / Health / Both middle at %"] = { "pinno", 965100, "" },
    ["arena / Health / Ghost opacity"] = { "pinno", 469100, "" },
    ["arena / Health / Ghost wait"] = { "pinno", 422400, "" },
    ["arena / Health / Grain opacity"] = { "pinno", 368200, "" },
    ["arena / Health / Hatch opacity (%)"] = { "pinno", 960900, "" },
    ["arena / Health / Hatch spacing (px)"] = { "pinno", 954500, "" },
    ["arena / Health / Heal flash fade (ms)"] = { "pinno", 364200, "" },
    ["arena / Health / Health background opacity"] = { "pinno", 413900, "" },
    ["arena / Health / Health fill opacity (%)"] = { "pinno", 969300, "" },
    ["arena / Health / Hit flash fade (ms)"] = { "pinno", 364400, "" },
    ["arena / Health / Hit flash thickness (px)"] = { "pinno", 445000, "" },
    ["arena / Health / Identity opacity"] = { "pinno", 596800, "" },
    ["arena / Health / Identity weight (px)"] = { "pinno", 593300, "" },
    ["arena / Health / Shadow X (px)"] = { "pinno", 577800, "" },
    ["arena / Health / Shadow Y (px)"] = { "pinno", 577700, "" },
    ["arena / Health / Shadow opacity"] = { "pinno", 610200, "" },
    ["arena / Health / Shadow softness (px)"] = { "pinno", 588900, "" },
    ["arena / Health / Shadow spread (px)"] = { "pinno", 616000, "" },
    ["arena / Health / Vibrancy %"] = { "pinno", 431100, "" },
    ["arena / Power / Power background opacity (%)"] = { "pinno", 392800, "" },
    ["arena / Power / Power border opacity (%)"] = { "pinno", 549600, "" },
    ["arena / Power / Power border thickness (px)"] = { "pinno", 427400, "" },
    ["arena / Power / Power fill opacity (%)"] = { "pinno", 386700, "" },
    ["arena / Power / Power gap (px)"] = { "pinno", 1031100, "" },
    ["arena / Power / Power height (px)"] = { "pinno", 1044900, "" },
    ["arena / Power / Power value opacity (%)"] = { "pinno", 901400, "" },
    ["arena / Power / Power value size (px)"] = { "pinno", 896000, "" },
    ["arena / Predictions / Absorbs opacity"] = { "pinno", 95800, "" },
    ["arena / Predictions / Heal absorbs opacity"] = { "pinno", 98300, "" },
    ["arena / Predictions / Incoming heals opacity"] = { "pinno", 99000, "" },
    ["arena / Predictions / Overshield opacity"] = { "pinno", 95300, "" },
    ["arena / Predictions / Your heals opacity"] = { "pinno", 98600, "" },
    ["arena / Rail / Maximum name width (px)"] = { "pinno", 906300, "" },
    ["arena / Rail / Rail X"] = { "pinno", 137000, "" },
    ["arena / Rail / Rail Y"] = { "pinno", 133200, "" },
    ["arena / Rail / Rail background opacity (%)"] = { "pinno", 921400, "" },
    ["arena / Rail / Rail bevel (px)"] = { "pinno", 1947600, "" },
    ["arena / Rail / Rail border opacity (%)"] = { "pinno", 1902400, "" },
    ["arena / Rail / Rail border thickness (px)"] = { "pinno", 1951800, "" },
    ["arena / Rail / Rail glow opacity (%)"] = { "pinno", 905000, "" },
    ["arena / Rail / Rail glow size (px)"] = { "pinno", 918900, "" },
    ["arena / Rail / Rail glow softness"] = { "pinno", 911000, "" },
    ["arena / Rail / Rail height (px)"] = { "pinno", 1676700, "" },
    ["arena / Rail / Rail name opacity (%)"] = { "pinno", 911700, "" },
    ["arena / Rail / Rail name size (px)"] = { "pinno", 921500, "" },
    ["arena / Text / Name darkness (%)"] = { "pinno", 908000, "" },
    ["arena / Text / Name opacity (%)"] = { "pinno", 908400, "" },
    ["arena / Text / Name shadow X (px)"] = { "pinno", 906500, "" },
    ["arena / Text / Name shadow Y (px)"] = { "pinno", 896700, "" },
    ["arena / Text / Name shadow opacity (%)"] = { "pinno", 897400, "" },
    ["arena / Text / Name size (px)"] = { "pinno", 894900, "" },
    ["arena / Text / Percent darkness (%)"] = { "pinno", 909900, "" },
    ["arena / Text / Percent opacity (%)"] = { "pinno", 911300, "" },
    ["arena / Text / Percent shadow X (px)"] = { "pinno", 907100, "" },
    ["arena / Text / Percent shadow Y (px)"] = { "pinno", 897400, "" },
    ["arena / Text / Percent shadow opacity (%)"] = { "pinno", 900900, "" },
    ["arena / Text / Percent size (px)"] = { "pinno", 946400, "" },
    ["portraits / PvP frames / Artwork opacity (%)"] = { "pinno", 523200, "" },
    ["portraits / PvP frames / Gap (px)"] = { "pinno", 522500, "" },
    ["portraits / PvP frames / Portrait X"] = { "pinno", 522500, "" },
    ["portraits / PvP frames / Portrait Y"] = { "pinno", 522500, "" },
    ["portraits / PvP frames / Size (px)"] = { "pinno", 1140600, "" },
}
for name, row in pairs(ARENA_SLIDERS) do SLIDERS[name] = row end
-- The enemy nameplates' page (docs/tasks/p2-plates.yaml), measured with no plate up: a slider
-- writes PinnoUI's own setting and repaints the skinned plates only.
local PLATES_SLIDERS = {
    ["Body / Well opacity (%)"] = 18000,
    ["Body / Face opacity (%)"] = 18000,
    ["Body / Quiet track height (%)"] = 18000,
    ["Body / Hatch opacity (%)"] = 18000,
    ["Body / Edge size (px)"] = 18000,
    ["Body / Edge opacity (%)"] = 18000,
    ["Body / Bloom opacity (%)"] = 18000,
    ["Body / Bloom size (px)"] = 100500,
    ["Body / Shadow opacity (%)"] = 18000,
    ["Body / Shadow size (px)"] = 18000,
    ["Body / Bloom spread (px)"] = 18000,
    ["Body / Ghost opacity (%)"] = 18000,
    ["Body / Ghost wait (s)"] = 20000,
    ["Body / Quest color opacity (%)"] = 18000,
    ["Rail / Rail X (px)"] = 18000,
    ["Rail / Rail Y (px)"] = 18000,
    ["Rail / Rail length (px)"] = 18000,
    ["Rail / Rail overhang left (px)"] = 18000,
    ["Rail / Rail overhang right (px)"] = 18000,
    ["Rail / Rail height (px)"] = 20000,
    ["Rail / Rail bevel (px)"] = 20000,
    ["Rail / Rail well opacity (%)"] = 18000,
    ["Rail / Rail edge size (px)"] = 18000,
    ["Rail / Rail edge opacity (%)"] = 18000,
    ["Rail / Name opacity (%)"] = 18000,
    ["Rail / Name size (px)"] = 18000,
    ["Rail / Compartment width (px)"] = 20000,
    ["Rail / Compartment well opacity (%)"] = 18000,
    ["Rail / Level opacity (%)"] = 18000,
    ["Rail / Level size (px)"] = 18000,
    ["Rail / Crest size (px)"] = 18000,
    ["Rail / Crest opacity (%)"] = 18000,
    ["Rail / Crest box opacity (%)"] = 18000,
}
for key, budget in pairs(PLATES_SLIDERS) do SLIDERS["plates / " .. key] = { "pinno", budget, "" } end

-- The Minimap page's sliders (docs/tasks/p1-minimap.yaml). This world has no game minimap, so
-- the minimap stays unavailable and each change only saves and refreshes the page.
local MINIMAP_SLIDERS = {
    ["Gap under the map (px)"] = 18000, ["Strip height (px)"] = 17400,
    ["Map border opacity (%)"] = 21000, ["Map border thickness (px)"] = 21000,
    ["Strip border opacity (%)"] = 21000, ["Strip border thickness (px)"] = 21000,
    ["Strip fill opacity (%)"] = 21000, ["Shadow opacity (%)"] = 21000, ["Shadow softness (px)"] = 21000,
    ["Divider opacity (%)"] = 21000, ["Divider width (px)"] = 18000, ["Divider inset (px)"] = 21000,
    ["Text opacity (%)"] = 21000, ["Text size (px)"] = 21000,
    -- Map size raised 22200 to 33500 in p3-settings-scale (D13): at the wider default window the
    -- drag reaches larger map sizes, which measure 27900 (21800 at the old width, either kit).
    ["Map size"] = 33500, ["Scale %"] = 22000, ["Mail icon size (px)"] = 21000,
}
-- Panel X and Panel Y rest here: this world's info panel has no center to read.
for name, budget in pairs(MINIMAP_SLIDERS) do SLIDERS["minimap / General / " .. name] = { "pinno", budget, "" } end

-- The sizes of the texts on the map are Daylight UI's own, at their measure (1854300) plus 2 percent: most of a step is its options
-- rows, read again after each write, and its info panel's layout. Daylight UI 3.4 walks more option rows than 3.1 did (Options/Registry.lua).
for _, name in ipairs({ "Zone name size", "Coordinates size", "Clock size" }) do
    SLIDERS["minimap / General / " .. name] = { "daylight", 1891400, "" }
end

-- Daylight UI's rows on PinnoUI's pages (docs/tasks/all-settings.yaml), the one each tab gives (slidersOf), at their measures plus 5
-- percent. Six million of a step is Daylight UI's: it dresses its bars, or lays its unit frames out, again after each setting of theirs.
for name, budget in pairs({
    ["allunits / Range / Out of range opacity"] = 6571100,
    ["character / Window / Character window scale"] = 234700,
    ["chat / History / Messages kept"] = 490900,
    ["chat / Messages / Link tooltip delay"] = 488400,
    ["chat / Whispers / Max whisper tiles"] = 490500,
    ["combattext / Look / Crit light"] = 24300,
    ["combattext / Messages / Low health and mana warning at"] = 25500,
    ["combattext / Streams / Left stream text size"] = 26500,
    ["cooldowns / Fading / Opacity"] = 6422000,
    ["cooldowns / Icons / Border thickness"] = 6426000,
    ["datatexts / Panel / Opacity"] = 998300,
    ["datatexts / Texts / Number of data texts"] = 988300,
    ["flight / Flight timer / Flight timer scale"] = 83200,
    ["loot / Loot feed / Loot feed line time"] = 142100,
    ["loot / Loot rolls / Result time"] = 102100,
    ["meters / Summary and threat windows / Threat meter rows"] = 1080300,
    ["minimap / Buttons and tracking / Minimap size"] = 1447300,
    ["npc / Window / NPC window scale"] = 160600,
    ["personal / Auras / Icon border size"] = 2007800,
    ["personal / Bars and text / Personal display width"] = 2047400,
    ["personal / Fading / Opacity"] = 2009300,
    ["personal / What shows / Personal display left / right"] = 2006400,
    ["procs / Every alert / Size of all alerts"] = 54700,
    ["questtracker / Behavior / Opacity"] = 996900,
    ["target / Combo points / Combo point border"] = 6932700,
}) do
    SLIDERS[name] = { "pinno", budget, "" }
end

-- The Buffs page's sliders (docs/tasks/p2-buffs.yaml). Each change saves, repaints the bars and
-- refreshes the page. Edge opacity rests here: it takes input only with a Custom edge.
local BUFFS_SLIDERS = {
    ["Shadow opacity (%)"] = 21000, ["Shadow spread (px)"] = 21000,
    ["Shadow drop (px)"] = 21000, ["Sweep opacity (%)"] = 21000, ["Inner shade opacity (%)"] = 21000,
    ["Timer size"] = 21000, ["Stacks size"] = 21000, ["Stacks opacity (%)"] = 21000, ["Edge opacity (%)"] = 21000,
}
for name, budget in pairs(BUFFS_SLIDERS) do SLIDERS["buffs / General / " .. name] = { "pinno", budget, "" } end

-- The Totems page's sliders (docs/tasks/totems-preview.yaml). Each change saves, dresses the timers
-- the game shows, refreshes the page and draws its preview (about 168000 of it).
local TOTEMS_SLIDERS = { "Edge opacity (%)", "Edge size (px)", "Strip opacity (%)", "Strip height (px)",
    "Glow opacity (%)", "Glow size (px)", "Shadow opacity (%)", "Shadow spread (px)", "Shadow drop (px)" }
for _, name in ipairs(TOTEMS_SLIDERS) do SLIDERS["totems / Look / " .. name] = { "pinno", 15000, "" } end

-- Daylight UI's own, at their measures plus 5 percent. About 6 million of each step is Daylight UI's: it dresses all its bars again after any
-- setting of its action bars, with Settings closed too. X and Y rest: the fake game gives the timers no place.
for name, budget in pairs({ ["Timers / Size"] = 6165000, ["Timers / Spacing"] = 6165000, ["Timers / Time left text size"] = 6235000, ["Fade / Opacity"] = 6160000 }) do
    SLIDERS["totems / " .. name] = { "daylight", budget, "" }
end

-- The Tooltips page's sliders (docs/tasks/p3-tooltips.yaml). Each change saves, paints the
-- tooltips' border again (none dressed in this world; test_tooltips_review1 measures what dressed
-- shells add) and refreshes the page.
for _, name in ipairs({ "Border opacity (%)", "Border size (px)" }) do
    SLIDERS["tooltips / General / " .. name] = { "pinno", 15000, "" }
end
-- The Druid bars page's sliders (docs/tasks/druid-bars-finish.yaml), a druid's two rows live. Each change saves, lays them
-- out and draws the preview's three stacks. A step of one of Daylight UI's lays every unit frame out, which is most of
-- it, as on the Target's Combo points tab. Each budget is its measure plus a fifth; druid-bars-fix1 added about a fifth to the
-- work of a Look step, and the three it put over (Glow softness, Shadow softness, Shadow spread) are that measure plus 2 percent.
local DRUID_SLIDERS = {
    ["Corner cut (px)"] = 1784000, ["Edge opacity (%)"] = 1597000, ["Edge thickness (px)"] = 1685000,
    ["Fill opacity (%)"] = 647000, ["Glow opacity (%)"] = 901000, ["Glow softness"] = 898000,
    ["Glow spread (px)"] = 974000, ["Shadow drop (px)"] = 1016000, ["Shadow opacity (%)"] = 945000,
    ["Shadow softness"] = 900000, ["Shadow spread (px)"] = 1063000, ["Texture opacity (%)"] = 642000,
    ["Well opacity (%)"] = 690000,
}
for name, budget in pairs(DRUID_SLIDERS) do SLIDERS["druidbars / Look / " .. name] = { "pinno", budget, "" } end
for name, budget in pairs({ ["Look / Druid form bars faint part opacity"] = 9605000, ["Layout / Druid form bars height"] = 10449000,
    ["Layout / Druid form bars spacing"] = 9732000, ["Text / Druid form bars text size"] = 9692000 }) do
    SLIDERS["druidbars / " .. name] = { "daylight", budget, "" }
end
-- The Target page's Combo points tab (docs/tasks/p2-combo.yaml). Each change saves, repaints the
-- pips and refreshes the page.
local COMBO_SLIDERS = {
    ["Housing opacity (%)"] = 21000, ["Edge opacity (%)"] = 21000, ["Edge size (px)"] = 21000,
    ["Shadow opacity (%)"] = 21000, ["Shadow spread (px)"] = 21000, ["Shadow drop (px)"] = 21000,
    ["Fill height (% of the pip)"] = 21000, ["Fill opacity (%)"] = 21000, ["Hatch opacity (%)"] = 21000,
    ["Stroke opacity (%)"] = 21000, ["Stroke size (px)"] = 21000, ["Hatch spacing (px)"] = 14000,
}
for name, budget in pairs(COMBO_SLIDERS) do SLIDERS["target / Combo points / " .. name] = { "pinno", budget, "" } end

-- The nameplate row's own sliders (plate readable pass), on the Target page's Combo points tab
-- and the Enemy nameplates page's: measured 11200 to 13500.
local PLATE_COMBO_SLIDERS = { "Row width (%)", "Plate X (px)", "Plate Y (px)", "Plate fill height (% of the pip)",
    "Plate fill opacity (%)", "Plate hatch opacity (%)", "Plate hatch spacing (px)", "Plate housing opacity (%)",
    "Plate edge opacity (%)", "Plate edge size (px)", "Plate shadow opacity (%)", "Plate shadow spread (px)",
    "Plate shadow drop (px)", "Plate stroke opacity (%)", "Plate stroke size (px)" }
for _, name in ipairs(PLATE_COMBO_SLIDERS) do
    SLIDERS["target / Combo points / " .. name] = { "pinno", 21000, "" }
    SLIDERS["plates / Combo points / " .. name] = { "pinno", 21000, "" }
end

-- Daylight UI's own pip size rows on the same tab (fix pass 1): its refresh lays every unit frame
-- out again, measured 382400.
SLIDERS["target / Combo points / Pip width (Daylight UI)"] = { "daylight", 459000, "" }
SLIDERS["target / Combo points / Pip height (Daylight UI)"] = { "daylight", 459000, "" }
SLIDERS["target / Combo points / Combo point spacing (Daylight UI)"] = { "daylight", 459000, "" }
SLIDERS["target / Combo points / Combo points left / right (Daylight UI)"] = { "daylight", 459000, "" }
SLIDERS["target / Combo points / Combo points up / down (Daylight UI)"] = { "daylight", 459000, "" }

-- The Portraits page's sliders (docs/tasks/p3-portraits.yaml). Each change saves, places and
-- paints every portrait and refreshes the page.
local PORTRAIT_SLIDERS = {
    General = { ["Bevel size (px)"] = 14000, ["Housing opacity (%)"] = 14000, ["Edge opacity (%)"] = 14000,
        ["Edge thickness (px)"] = 14000 },
}
for _, tab in ipairs({ "Player", "Target", "Party" }) do
    PORTRAIT_SLIDERS[tab] = { ["Size (px)"] = 14000, ["Gap (px)"] = 14000, ["Artwork opacity (%)"] = 14000,
        ["Portrait X"] = 14000, ["Portrait Y"] = 14000 }
end
for tab, rows in pairs(PORTRAIT_SLIDERS) do
    for name, budget in pairs(rows) do SLIDERS["portraits / " .. tab .. " / " .. name] = { "pinno", budget, "" } end
end

-- The Text banners page's sliders (docs/tasks/text-banners.yaml). Each change saves, draws the banner's preview and refreshes the page. This
-- world has no Quality of Life or Quests module, so of the banners only the pull timer is there; test_p3_preview_surfaces measures a drawn preview.
for tab, names in pairs({
    ["All banners"] = { "Shadow (%)" },
    ["Level up"] = { "Star (%)", "Level number (%)", "Level number text size", "Tag (%)", '"Level up" (%)', '"Level up" text size', "Gains card (%)", "Stat gains (%)", "Stat gains text size", "Talent points (%)", "Talent points text size", "Glow and flash (%)" },
    ["Zone title"] = { "Card (%)", "Zone name (%)", "Zone name text size", "Tag (%)", '"Entering" (%)', '"Entering" text size', "Subzone card (%)", "Subzone (%)", "Subzone text size", "PvP status (%)", "PvP status text size", "Glow and flash (%)" },
    ["Quest progress"] = { "Card (%)", "Objective (%)", "Objective text size", "Count (%)", "Count text size", "Bar (%)" },
    ["Pull timer"] = { "Star (%)", "Number (%)", "Number text size", "Last seconds: how many", "Tag (%)", '"Pull" (%)', '"Pull" text size' },
    ["Reputation"] = { "Card (%)", "Faction (%)", "Faction text size", "Bar (%)", "Tag (%)", "Standing (%)", "Standing text size", "Glow and flash (%)" },
    ["Death"] = { "Card (%)", "Main words (%)", "Main words text size", "Tag (%)", "Small words (%)", "Small words text size" },
    ["Flight landing"] = { "Card (%)", "Place (%)", "Place text size", "Tag (%)", '"Welcome to" (%)', '"Welcome to" text size', "Glow and flash (%)" },
    ["Crowd control alert"] = { "Card (%)", "Effect (%)", "Effect text size", "Time left (%)", "Time left text size", "Bar (%)", "Icon size", "Bar height", "Bar width" },
}) do
    for _, name in ipairs(names) do SLIDERS["banners / " .. tab .. " / " .. name] = { "pinno", tab == "Pull timer" and 94000 or 40000, "" } end   -- 89300 on the live pull timer, 36100
end
SLIDERS["banners / Pull timer / Last seconds: how many"][2] = 147400 -- measured 140300

-- The Healer mana page's sliders (docs/tasks/healer-mana-settings-coverage.md). Each change saves, draws the page's preview and refreshes the page.
for tab, names in pairs({
    General = { "Bar width (px)", "Bar height (px)", "Spacing (px)", "Scale %" },
    Colors = { "Bar opacity", "Track opacity", "Low mana at (%)", "Low mana opacity" },
    Text = { "Text size (px)", "Text opacity" },
}) do
    for _, name in ipairs(names) do SLIDERS["healermana / " .. tab .. " / " .. name] = { "pinno", 93400, "" } end   -- 69000 to 88900
end

-- The AFK screen page's sliders (docs/tasks/afk-screen.yaml). Each change saves, draws the page's preview and refreshes the page.
for tab, names in pairs({
    Screen = { "Slide in time", "Figure size", "Name size", "Clock size", "Text size" },
    Colors = { "World dimming (%)", "Panel (%)", "Figure and eyes (%)", "Name card (%)", "Name (%)", "Level card (%)", "Level and class (%)", "Away tag (%)",
        "Time away (%)", "Clock (%)", "Details card (%)", "Detail names (%)", "Details (%)", "Fact card (%)", "Fact heading (%)", "Fact (%)",
        "How to come back (%)" },
}) do
    for _, name in ipairs(names) do SLIDERS["afk / " .. tab .. " / " .. name] = { "pinno", 147300, "" } end   -- 138400 to 140200
end

-- The combat text page's sliders, measured 65600 to 67900, plus 5 percent.
for _, name in ipairs({ "Combat text size", "Combat text opacity", "Combat text time on screen", "Height over the nameplate" }) do
    SLIDERS["combattext / PinnoUI's text / " .. name] = { "pinno", 71300, "" }
end
SLIDERS["afk / Screen / Name size"][2] = 161700 -- measured 154000
SLIDERS["afk / Screen / Text size"][2] = 210700 -- measured 200600

-- The Windows page's sliders (docs/tasks/windows-one-look.yaml): each layer of the shared look with its color
-- and opacity in one control, the sizes, and the quest tracker's own rows. Each change saves, refreshes its row,
-- draws the preview and repaints the dressed Character window (windowsOn). No quest surface is shown in the lag world.
local WINDOW_SLIDERS = {}
for _, name in ipairs({ "Background (%)", "Border (%)", "Border size (px)", "Inner shadow (%)", "Header tint (%)", "Top line (%)",
    "Top line size (px)", "Header rule (%)", "Active tab line (%)", "Active tab line size (px)", "Section rules (%)", "Rule size (px)",
    "Side panes (%)", "Footer rule (%)", "Button background (%)", "Button border (%)", "Button, field and tile border size (px)",
    "Search background (%)", "Chip border and control lines (%)", "Typing line and chip mark (%)", "Typing box border (%)", "Typing box under the pointer (%)",
    "Typing box line under the pointer (%)", "Typing box while you type (%)", "Typing line size (px)",
    "Chip and tag background (%)", "Item tile background (%)", "Item tile border (%)", "Rarity edge (%)", "Rarity edge size (px)",
    "Slot and icon background (%)", "Hover tint (%)", "Hover edge and icons (%)", "Selected row (%)", "Selected row edge size (px)",
    "Bag category rules (%)", "Progress track (%)", "Progress fill (%)",
    "Dropdown arrow and list mark size (px)", "Dropdown arrow and picked row (%)", "Dropdown background (%)", "Open list background (%)",
    "Open list row under the pointer (%)", "Slider handle center (%)", "Slider handle glow (%)", "Slider handle size (px)",
    "Picked chip wash opacity (%)", "Slider handle while dragged (%)", "Slider handle glow while dragged opacity (%)", "Slider line and handle (%)", "Switch and list mark while off (%)", "Switch size (px)",
    "Switch while on (%)", "Control text (%)", "Dividing lines (%)", "Dividing lines size (px)", "Dots beside your character (%)", "Empty gear slots (%)",
    "Empty slots' and missing enchants' text (%)",
    "Scrollbar (%)", "Scrollbar size (px)", "Scrollbar track (%)", "Stat box titles (%)", "Title strip, foot strip and stat boxes (%)" }) do
    WINDOW_SLIDERS[#WINDOW_SLIDERS + 1] = "windows / Shared look / " .. name
end
for _, name in ipairs({ "Background opacity (%)", "Border opacity (%)", "Shadow opacity (%)", "Header rule opacity (%)", "Header rule size (px)",
    "Zone name tag (%)", "Tag background (%)", "Quests badge (%)", "Tracked quest plate (%)", "Tracked quest edge and pointer opacity (%)",
    "Tracked quest edge and pointer size (px)", "Other headings badge (%)" }) do
    WINDOW_SLIDERS[#WINDOW_SLIDERS + 1] = "windows / Quest tracker / " .. name
end

-- The release only ends the gesture: a slider stores each value as it draws it (D15), so the repaint is in the
-- held frames. test_windows_quests_perf and test_windows_reach_perf hold the populated windows' repaints.
local RELEASE = {}
for _, name in ipairs(WINDOW_SLIDERS) do SLIDERS[name], RELEASE[name] = { "pinno", 15000, "" }, 16000 end
SLIDERS["windows / Spellbook and more / Spellbook scale"] = { "pinno", 200800, "" } -- Daylight UI's own. 167300, times 1.2.

-- The Data bar page's sliders (docs/tasks/databar-page.yaml) in the comic look, at their measures plus 2 percent; its own are in
-- lag_budgets_comic.lua. Each change saves and draws the bar's preview.
-- Most of a step on Daylight UI's own is its options rows, read again after each write, and its info panel's layout. X and Y rest: the
-- fake game gives the bar no place.
for name, budget in pairs({ ["Bar / Data bar width"] = 2394700, ["Bar / Data bar height"] = 2391100, ["Bar / Data bar text size"] = 2374700,
    ["Fade / Opacity"] = 2353600 }) do   -- measured 2347800, 2344300, 2328200 and 2307500
    SLIDERS["databar / " .. name] = { "daylight", budget, "" }
end

-- The Icons sections (docs/tasks/frame-icons.yaml). Each step writes one of Daylight UI's unit frame settings, after which it lays out its
-- own frames: 5.6 million of a step's instructions with PinnoUI's frames off. Budgets are the measure plus a fifth.
do
    local placed = { "Raid marker", "Leader crown", "Role icon", "Ready check", "Summon", "Rez" }
    for page, budget in pairs({ party = 7310000, raid = 7030000 }) do
        for _, name in ipairs(placed) do
            for _, what in ipairs({ "size", "left / right", "up / down" }) do
                SLIDERS[("%s / Icons / %s %s"):format(page, name, what)] = { "daylight", budget, "" }
            end
        end
    end
    SLIDERS["party / Icons / Leader crown pixel size"] = { "daylight", 7310000, "" }
    SLIDERS["party / Icons / PvP flag size"] = { "daylight", 7310000, "" }
    SLIDERS["target / Icons / Raid marker size"] = { "daylight", 3150000, "" }
    for _, name in ipairs({ "Leader crown size", "Level text size", "PvP flag size", "Raid marker size" }) do
        SLIDERS["focus / Icons / " .. name] = { "daylight", 2790000, "" }
    end
end

-- The Target's Threat and damage section (docs/tasks/target-extras.yaml): Daylight UI's rows, then PinnoUI's own.
do
    for _, name in ipairs({ "left / right", "up / down", "width", "height", "text size" }) do
        SLIDERS["target / Threat and damage / Threat tag " .. name] = { "daylight", 3150000, "" }
    end
    for name, budget in pairs({ ["Threat opacity"] = 862000, ["Threat thickness (px)"] = 942000, ["Threat offset (px)"] = 939000,
        ["Threat number opacity"] = 351000, ["Tag background opacity"] = 354000, ["Tag border opacity"] = 798000,
        ["Tag border thickness (px)"] = 1020000, ["Shade opacity"] = 349000, ["Shade line opacity"] = 349000,
        ["Shade line thickness (px)"] = 432000, ["Skull opacity"] = 348000, ["Skull size (px, 0 fits)"] = 347000 }) do
        SLIDERS["target / Threat and damage / " .. name] = { "pinno", budget, "" }
    end
end

-- Measured again with the icons on these frames (D15), each to its measure plus a fifth.
for name, budget in pairs({
    ["focus / Health / Both middle at %"] = 433000,
    ["focus / Health / Hatch opacity (%)"] = 429000,
    ["focus / Health / Hatch spacing (px)"] = 426000,
    ["focus / Health / Health fill opacity (%)"] = 435000,
    ["focus / Rail / Maximum name width (px)"] = 406000,
    ["focus / Rail / Rail X"] = 59000,
    ["focus / Rail / Rail Y"] = 58000,
    ["focus / Rail / Rail background opacity (%)"] = 410000,
    ["focus / Rail / Rail glow opacity (%)"] = 404000,
    ["focus / Rail / Rail glow size (px)"] = 407000,
    ["focus / Rail / Rail glow softness"] = 407000,
    ["focus / Rail / Rail name opacity (%)"] = 404000,
    ["focus / Rail / Rail name size (px)"] = 409000,
    ["focus / Text / Name opacity (%)"] = 402000,
    ["focus / Text / Percent darkness (%)"] = 403000,
    ["focus / Text / Percent opacity (%)"] = 404000,
    ["focus / Text / Percent shadow X (px)"] = 401000,
    ["focus / Text / Percent shadow opacity (%)"] = 403000,
    ["focus / Text / Percent size (px)"] = 422000,
    ["party / General / Rail height"] = 1123000,
    ["target / Appearance / Crest opacity"] = 410000,
    ["target / Appearance / Rail divider opacity"] = 412000,
}) do SLIDERS[name][2] = budget end

-- Measured with the raid's debuffs and crowd control icons on, and the target outline (group-auras-default), each to its measure
-- plus a fifth.
for name, budget in pairs({
    ["party / Auras / Icon opacity (%)"] = 176000,
    ["party / Cast / Gap"] = 187000,
    ["party / Cast / Hold (seconds)"] = 184000,
    ["party / Cast / Stripe opacity (%)"] = 184000,
    ["party / Cast / Stripe spacing"] = 183000,
    ["party / Prediction / Absorbs opacity (%)"] = 174000,
    ["party / Prediction / Heal absorbs opacity (%)"] = 174000,
    ["party / Prediction / Incoming heals opacity (%)"] = 174000,
    ["party / Prediction / Overshield opacity (%)"] = 174000,
    ["party / Prediction / Your heals opacity (%)"] = 174000,
    ["party / States / Outline distance"] = 612000,
    ["party / States / Outline opacity (%)"] = 649000,
    ["party / States / Outline thickness"] = 726000,
    ["raid / Auras / Backing opacity (%)"] = 129000,
    ["raid / Auras / Backing size"] = 98000,
    ["raid / Auras / Buff outline opacity (%)"] = 129000,
    ["raid / Auras / Buff outline size"] = 98000,
    ["raid / Auras / Buff time size"] = 98000,
    ["raid / Auras / Debuff count"] = 335000,
    ["raid / Auras / Debuff time size"] = 98000,
    ["raid / Auras / Icon opacity (%)"] = 98000,
    ["raid / Auras / Shadow drop"] = 98000,
    ["raid / Auras / Shadow opacity (%)"] = 129000,
    ["raid / Auras / Stack size"] = 98000,
    ["raid / Auras / Time and stack text opacity (%)"] = 129000,
    ["raid / Prediction / Absorbs opacity (%)"] = 98000,
    ["raid / Prediction / Heal absorbs opacity (%)"] = 98000,
    ["raid / Prediction / Incoming heals opacity (%)"] = 98000,
    ["raid / Prediction / Overshield opacity (%)"] = 98000,
    ["raid / Prediction / Your heals opacity (%)"] = 98000,
    ["raid / States / Outline distance"] = 472000,
    ["raid / States / Outline opacity (%)"] = 466000,
    ["raid / States / Outline thickness"] = 555000,
    ["raid / States / Word size"] = 297000,
}) do SLIDERS[name][2] = budget end


-- The Settings grip's budget per page, measured the same way. Party measured 356000, Raid 440500,
-- Plates 300800 with Daylight UI's target highlight rows on its General tab, 355600 with the
-- nameplate combo switch and Daylight UI's two combo rows added there (they moved to the page's
-- own Combo points tab in the plate readable pass), Totems 536200.
-- Raised in p3-settings-scale (D13), each to its measure plus 5 percent: the kit's larger
-- controls (Style.KIT) cost each live reflow more. Raid 520100 to 547800 (530000 to 575000),
-- Minimap 843600 to 856800 (850000 to 900000), Totems 595700 to 601400, also taken mid-glide
-- (600000 to 632000). With the old kit and the new window each measures as before. Tooltips
-- 217400 (p3-tooltips).
-- Lowered in bug-focus-combat-drag: built unit tables no longer remake each other, and the target
-- of target's grip fell from 1355000 to 272400, now its measure plus 5 percent.
-- Lowered in p3-preview-c1: the preview sits in its own column, so a grip frame no longer redraws
-- it, and the Player and Target pages fell under half their budgets (169400 each, against 353000
-- and 364000), each to its measure plus 5 percent.
-- Lowered in speedup-settings: Daylight UI's options rows are read once a frame, the Chat scope's
-- in one pass, so the chat grip fell from about 2 million to 613100, now its measure plus 5 percent.
-- Lowered in p3-settings-shell: a grip step draws no shell, spine band, footer or section art (they
-- stretch by their anchors), so every page fell (Threat 200000 to 55000, Player 169400 to 105900,
-- Windows 1613400), each to its measure plus 5 percent.
-- Lowered in windows-one-look: 53 rows in place of 323 (Windows 1159800), to its measure plus 5 percent.
-- Raised in global-controls-step2: 13 more rows on Windows (1523100, from 1205300), to its measure plus 5 percent.
-- Raised in shared-media-names: Daylight UI's window bar texture row on Windows (1838900), to its measure plus 5 percent.
-- Raised in global-links-panels: source tags on Minimap (751500) and Tooltips (139900), to their measure plus 2 percent.
-- Raised in native-cards: the "Managed in Daylight" card on thirteen pages, each to its measure plus 5 percent.
-- Raised in global-text: seven more rows on Global appearance's Typography (294200) and a tag on Minimap (775300), to
-- their measure plus 2 percent.
-- Raised in group-pets: two more buttons on the Party page (294500), to its measure plus half a percent.
-- Raised in lane-look-mail: the Mail icon section on Minimap (847200), to its measure plus 2 percent.
-- Raised in lane-map-texts: thirteen rows of Daylight UI's own on Minimap (2023900), so each redraw reads its options rows once, to its
-- measure plus 2 percent.
-- Raised in Study 071: the Window font row on Global appearance (336100), to its measure plus 2 percent.
-- Raised with the smooth slants and bands on Minimap (2067000), to its measure plus 2 percent.
-- Added with the AFK screen page (209900), its measure plus 2 percent.
-- Raised with the comic look rows and the page tab they add on the Data bar (1179700), the same way.
-- Raised with the five Size rows on Enemy nameplates (404200, and 307300 without them), the same way.
-- Added or measured again with Daylight UI's settings on PinnoUI's pages (docs/tasks/all-settings.yaml), their measures plus 5 percent:
-- those pages, Damage meters, Player and Global appearance.
-- Lowered with one read of the pixel a placed piece (Geometry.At): Profiles (174500), to its measure plus 5 percent.
local GRIP_BUDGET = { general = 433200, actionbars = 491500, profiles = 183300, meters = 285100, threat = 73000, chat = 622000, xp = 213000, player = 74000, target = 119000,
    targettarget = 235000, focus = 139000, focustarget = 255400, pet = 125700, arena = 204800, boss = 125100, party = 304600, raid = 485000, plates = 412300, minimap = 2108400,
    buffs = 522000, totems = 482000, portraits = 463500, windows = 2586700, tooltips = 217000, banners = 182000, afk = 214100, healermana = 188100, datatexts = 615900, loot = 616200,
    flight = 402000, databar = 1203300, druidbars = 2903000,
    allunits = 112800, personal = 301000, combattext = 413800, cooldowns = 207100, procs = 402700,
    questtracker = 36200, questjournal = 39600, character = 534800, bags = 39700, npc = 366500, auction = 39600, life = 36800 }

-- A budget check: problems when ticks is over budget, or under half of it.
-- Lowered 2026-12-19 (p3-settings-controls). The Fuse draws its ash as one tiled texture and its
-- ember and drawing context once, so a held frame's own drawing fell from about 11500 to 6500 Lua
-- instructions (meters Scale % 11300 on main, 6500 here). A page that redraws its controls on
-- each held frame fell further (threat Accents 47500 against its 97000). Each slider whose frame
-- fell under half its budget has a row here, keyed by the slider and the budget it replaces, so a
-- slider measured on two looks has a row for each. A row is the measure plus about a fifth, and
-- at least 3000 over it: where the drag starts moves a held frame by about 2400 (party Icon size
-- measured 6400 and 8800 in two sweeps). budgetCheck reads a row before the slider's own budget.
local FUSE_BUDGET = {
    ["buffs / General / Inner shade opacity (%)|21000"] = 9400,
    ["buffs / General / Shadow drop (px)|21000"] = 11800,
    ["buffs / General / Shadow opacity (%)|21000"] = 9400,
    ["buffs / General / Shadow spread (px)|21000"] = 9400,
    ["buffs / General / Stacks opacity (%)|21000"] = 9400,
    ["buffs / General / Stacks size|21000"] = 9400,
    ["buffs / General / Sweep opacity (%)|21000"] = 9700,
    ["buffs / General / Timer size|21000"] = 9400,
    ["chat / Appearance / Chat text size|13000"] = 9100,
    ["chat / Appearance / Window border opacity|100000"] = 108100, -- measured 102900 with the typing field's edge, line and tag
    ["focus / Cast bar / Fill opacity|14500"] = 10000,
    ["focus / Cast bar / Opacity|14000"] = 9800,
    ["focus / Cast bar / Saturation %|14500"] = 10000,
    ["focus / Cast bar / Text opacity|14500"] = 10100,
    ["focus / Cast bar / Track opacity|14500"] = 10000,
    ["focus / General / Scale %|14000"] = 9700,
    ["focus / Threat / Threat opacity (%)|17000"] = 11100,
    ["actionbars / Look / Panel fill opacity|13500"] = 9500,
    ["general / Unit frames / Health border opacity|13000"] = 9400,
    ["general / Unit frames / Health shadow opacity|13000"] = 9400,
    ["general / Unit frames / Power opacity|13000"] = 9400,
    ["meters / Layout / Scale %|14000"] = 9500,
    ["party / Auras / Backing opacity (%)|14000"] = 9400,
    ["party / Auras / Backing size|14000"] = 9400,
    ["party / Auras / Buff count|14000"] = 9400,
    ["party / Auras / Buff outline opacity (%)|14000"] = 9400,
    ["party / Auras / Buff outline size|14000"] = 9400,
    ["party / Auras / Buff time size|14000"] = 9400,
    ["party / Auras / Debuff count|14000"] = 9400,
    ["party / Auras / Debuff time size|14000"] = 9400,
    ["party / Auras / Gap after rows|14000"] = 9400,
    ["party / Auras / Gap|14000"] = 9400,
    ["party / Auras / Icon count|14000"] = 9400,
    ["party / Auras / Icon size|14000"] = 9400,
    ["party / Auras / Icon spacing|14000"] = 9400,
    ["party / Auras / Row opacity (%)|14000"] = 9400,
    ["party / Auras / Shadow drop|14000"] = 9400,
    ["party / Auras / Shadow opacity (%)|14000"] = 9400,
    ["party / Auras / Stack size|14000"] = 9400,
    ["party / Auras / Time and stack text opacity (%)|14000"] = 9400,
    ["party / Auras / Well opacity (%)|14000"] = 9400,
    ["party / Auras / X offset|14000"] = 9400,
    ["party / Auras / Y offset|14000"] = 9400,
    ["party / Cast / Bloom opacity (%)|14000"] = 9400,
    ["party / Cast / Bloom softness|14000"] = 9400,
    ["party / Cast / Bloom spread|14000"] = 9400,
    ["party / Cast / End cut|14000"] = 9400,
    ["party / Cast / Fill opacity (%)|14000"] = 9400,
    ["party / Cast / Gap|14000"] = 9400,
    ["party / Cast / Height|14000"] = 9400,
    ["party / Cast / Hold (seconds)|14000"] = 9400,
    ["party / Cast / Leading edge opacity (%)|14000"] = 9400,
    ["party / Cast / Leading edge width|14000"] = 9400,
    ["party / Cast / Leading glow opacity (%)|14000"] = 9400,
    ["party / Cast / Leading glow width|14000"] = 9400,
    ["party / Cast / Line opacity (%)|14000"] = 9400,
    ["party / Cast / Line thickness|14000"] = 9400,
    ["party / Cast / Middle stop (%)|14000"] = 9400,
    ["party / Cast / Rim opacity (%)|14000"] = 9400,
    ["party / Cast / Rim width|14000"] = 9400,
    ["party / Cast / Shadow opacity (%)|14000"] = 9400,
    ["party / Cast / Shadow softness|14000"] = 9400,
    ["party / Cast / Shadow spread|14000"] = 9400,
    ["party / Cast / Spell opacity (%)|14000"] = 9400,
    ["party / Cast / Spell size|14000"] = 9400,
    ["party / Cast / Stripe opacity (%)|14000"] = 9400,
    ["party / Cast / Stripe spacing|14000"] = 9400,
    ["party / Cast / Tail cut|14000"] = 9400,
    ["party / Cast / Tick opacity (%)|14000"] = 9400,
    ["party / Cast / Tick width|14000"] = 9400,
    ["party / Cast / Time opacity (%)|14000"] = 9400,
    ["party / Cast / Time size|14000"] = 9400,
    ["party / Cast / Well opacity (%)|14000"] = 9400,
    ["party / Cast / X offset|14000"] = 9400,
    ["party / Cast / Y offset|14000"] = 9400,
    ["party / Dispel / Height|14000"] = 9400,
    ["party / Dispel / Highlight opacity (%)|14000"] = 9400,
    ["party / Dispel / Rim opacity (%)|14000"] = 9400,
    ["party / Dispel / Rim thickness|14000"] = 9400,
    ["party / Dispel / Square opacity (%)|14000"] = 9400,
    ["party / Edges / Bloom opacity (%)|14000"] = 9400,
    ["party / Edges / Drop|14000"] = 9400,
    ["party / Edges / Rim opacity (%)|14000"] = 9400,
    ["party / Edges / Shadow opacity (%)|14000"] = 9400,
    ["party / Edges / Spread|14000"] = 9400,
    ["party / General / Body height|14000"] = 9400,
    ["party / General / Member spacing|14000"] = 9400,
    ["party / General / Power gap|14000"] = 9400,
    ["party / General / Rail height|14000"] = 9400,
    ["party / General / Right angle cut|14000"] = 9400,
    ["party / General / Width|14000"] = 9400,
    ["party / Health / Darkness (%)|14000"] = 9400,
    ["party / Health / Fill opacity (%)|14000"] = 9400,
    ["party / Health / Inset from end|14000"] = 9400,
    ["party / Health / Line opacity (%)|14000"] = 9400,
    ["party / Health / Line thickness|14000"] = 9400,
    ["party / Health / Stripe opacity (%)|14000"] = 9400,
    ["party / Health / Text opacity (%)|14000"] = 9400,
    ["party / Health / Text shadow X|14000"] = 9400,
    ["party / Health / Text shadow Y|14000"] = 9400,
    ["party / Health / Text shadow opacity (%)|14000"] = 9400,
    ["party / Health / Text size|14000"] = 9400,
    ["party / Health / Vertical offset|14000"] = 9400,
    ["party / Health / Well opacity (%)|14000"] = 9400,
    ["party / Power / Fill opacity (%)|14000"] = 9400,
    ["party / Power / Rim opacity (%)|14000"] = 9400,
    ["party / Power / Well opacity (%)|14000"] = 9400,
    ["party / Prediction / Absorbs opacity (%)|14000"] = 9400,
    ["party / Prediction / Heal absorbs opacity (%)|14000"] = 9400,
    ["party / Prediction / Incoming heals opacity (%)|14000"] = 9400,
    ["party / Prediction / Overshield opacity (%)|14000"] = 9400,
    ["party / Prediction / Your heals opacity (%)|14000"] = 9400,
    ["party / Rail / Divider opacity (%)|14000"] = 9400,
    ["party / Rail / Level opacity (%)|14000"] = 9400,
    ["party / Rail / Name opacity (%)|14000"] = 9400,
    ["party / Rail / Rim opacity (%)|14000"] = 9400,
    ["party / Rail / Rim thickness|14000"] = 9400,
    ["party / Rail / Well opacity (%)|14000"] = 9400,
    ["party / States / Dead fill opacity (%)|14000"] = 9400,
    ["party / States / Ghost fill opacity (%)|14000"] = 9400,
    ["party / States / Line opacity (%)|14000"] = 9400,
    ["party / States / Line thickness|14000"] = 9400,
    ["party / States / Offline fill opacity (%)|14000"] = 9400,
    ["party / States / Power fill opacity (%)|14000"] = 9400,
    ["party / States / Word opacity (%)|14000"] = 9400,
    ["party / States / Word size|14000"] = 9400,
    ["pet / General / Scale %|14000"] = 9700,
    ["plates / Combo points / Plate X (px)|21000"] = 9400,
    ["plates / Combo points / Plate Y (px)|21000"] = 9400,
    ["plates / Combo points / Plate edge opacity (%)|21000"] = 9400,
    ["plates / Combo points / Plate edge size (px)|21000"] = 11800,
    ["plates / Combo points / Plate fill height (% of the pip)|21000"] = 9400,
    ["plates / Combo points / Plate fill opacity (%)|21000"] = 9400,
    ["plates / Combo points / Plate hatch opacity (%)|21000"] = 9700,
    ["plates / Combo points / Plate hatch spacing (px)|21000"] = 9700,
    ["plates / Combo points / Plate housing opacity (%)|21000"] = 9400,
    ["plates / Combo points / Plate shadow drop (px)|21000"] = 11800,
    ["plates / Combo points / Plate shadow opacity (%)|21000"] = 9400,
    ["plates / Combo points / Plate shadow spread (px)|21000"] = 9400,
    ["plates / Combo points / Plate stroke opacity (%)|21000"] = 11800,
    ["plates / Combo points / Plate stroke size (px)|21000"] = 11800,
    ["player / Appearance / Text opacity|14000"] = 9900,
    ["player / Visibility / Opacity|14000"] = 9900,
    ["portraits / General / Bevel size (px)|14000"] = 9500,
    ["portraits / General / Edge opacity (%)|14000"] = 9500,
    ["portraits / General / Housing opacity (%)|14000"] = 9500,
    ["portraits / Party / Artwork opacity (%)|14000"] = 9500,
    ["portraits / Party / Gap (px)|14000"] = 9500,
    ["portraits / Party / Portrait X|14000"] = 9500,
    ["portraits / Party / Portrait Y|14000"] = 9500,
    ["portraits / Party / Size (px)|14000"] = 9500,
    ["portraits / Player / Artwork opacity (%)|14000"] = 9500,
    ["portraits / Player / Gap (px)|14000"] = 9500,
    ["portraits / Player / Portrait X|14000"] = 9500,
    ["portraits / Player / Portrait Y|14000"] = 9500,
    ["portraits / Player / Size (px)|14000"] = 9500,
    ["portraits / Target / Artwork opacity (%)|14000"] = 9500,
    ["portraits / Target / Gap (px)|14000"] = 9500,
    ["portraits / Target / Portrait X|14000"] = 9500,
    ["portraits / Target / Portrait Y|14000"] = 9500,
    ["portraits / Target / Size (px)|14000"] = 9500,
    ["raid / Auras / Backing opacity (%)|14000"] = 9500,
    ["raid / Auras / Backing size|14000"] = 9600,
    ["raid / Auras / Buff count|14000"] = 9600,
    ["raid / Auras / Buff outline opacity (%)|14000"] = 9500,
    ["raid / Auras / Buff outline size|14000"] = 9600,
    ["raid / Auras / Buff time size|14000"] = 9500,
    ["raid / Auras / Debuff count|14000"] = 9500,
    ["raid / Auras / Debuff time size|14000"] = 9500,
    ["raid / Auras / Gap after rows|14000"] = 9500,
    ["raid / Auras / Gap|14000"] = 9500,
    ["raid / Auras / Icon size|14000"] = 9500,
    ["raid / Auras / Icon spacing|14000"] = 9500,
    ["raid / Auras / Row opacity (%)|14000"] = 9500,
    ["raid / Auras / Shadow drop|14000"] = 9600,
    ["raid / Auras / Shadow opacity (%)|14000"] = 9500,
    ["raid / Auras / Stack size|14000"] = 9500,
    ["raid / Auras / Time and stack text opacity (%)|14000"] = 9500,
    ["raid / Auras / Well opacity (%)|14000"] = 9500,
    ["raid / Auras / X offset|14000"] = 9500,
    ["raid / Auras / Y offset|14000"] = 9500,
    ["raid / Dispel / Height|14000"] = 9500,
    ["raid / Dispel / Highlight opacity (%)|14000"] = 9500,
    ["raid / Dispel / Rim opacity (%)|14000"] = 9500,
    ["raid / Dispel / Square opacity (%)|14000"] = 9500,
    ["raid / Dispel / Square size|14000"] = 9500,
    ["raid / Edges / Bloom opacity (%)|14000"] = 9500,
    ["raid / Edges / Drop|14000"] = 9600,
    ["raid / Edges / Rim opacity (%)|14000"] = 9500,
    ["raid / Edges / Shadow opacity (%)|14000"] = 9500,
    ["raid / Edges / Spread|14000"] = 9600,
    ["raid / Edges / Thickness|14000"] = 9600,
    ["raid / General / Group spacing|14000"] = 9500,
    ["raid / General / Groups shown|14000"] = 9600,
    ["raid / General / Height|14000"] = 9500,
    ["raid / General / Member spacing|14000"] = 9500,
    ["raid / General / Power height|14000"] = 9500,
    ["raid / General / Right angle cut|14000"] = 9500,
    ["raid / Health / Fill opacity (%)|14000"] = 9500,
    ["raid / Health / Line opacity (%)|14000"] = 9500,
    ["raid / Health / Stripe opacity (%)|14000"] = 9600,
    ["raid / Health / Well opacity (%)|14000"] = 9500,
    ["raid / Power / Fill opacity (%)|14000"] = 9500,
    ["raid / Power / Well opacity (%)|14000"] = 9500,
    ["raid / Prediction / Absorbs opacity (%)|14000"] = 9500,
    ["raid / Prediction / Heal absorbs opacity (%)|14000"] = 9500,
    ["raid / Prediction / Incoming heals opacity (%)|14000"] = 9500,
    ["raid / Prediction / Overshield opacity (%)|14000"] = 9500,
    ["raid / Prediction / Your heals opacity (%)|14000"] = 9500,
    ["raid / States / Dead fill opacity (%)|14000"] = 9500,
    ["raid / States / Distance from edge|14000"] = 9600,
    ["raid / States / Ghost fill opacity (%)|14000"] = 9500,
    ["raid / States / Line opacity (%)|14000"] = 9500,
    ["raid / States / Line thickness|14000"] = 9600,
    ["raid / States / Offline fill opacity (%)|14000"] = 9500,
    ["raid / States / Power fill opacity (%)|14000"] = 9500,
    ["raid / States / Word opacity (%)|14000"] = 9500,
    ["raid / States / Word size|14000"] = 9500,
    ["raid / Text / Name darkness (%)|14000"] = 9500,
    ["raid / Text / Name opacity (%)|14000"] = 9500,
    ["raid / Text / Name shadow X|14000"] = 9500,
    ["raid / Text / Name shadow Y|14000"] = 9500,
    ["raid / Text / Name shadow opacity (%)|14000"] = 9500,
    ["raid / Text / Name size|14000"] = 9500,
    ["raid / Text / Percent darkness (%)|14000"] = 9500,
    ["raid / Text / Percent opacity (%)|14000"] = 9500,
    ["raid / Text / Percent shadow X|14000"] = 9500,
    ["raid / Text / Percent shadow Y|14000"] = 9500,
    ["raid / Text / Percent shadow opacity (%)|14000"] = 9500,
    ["target / Appearance / Absorbs opacity|17800"] = 11000,
    ["target / Appearance / Expiring from (s)|17200"] = 10500,
    ["target / Appearance / Rail level opacity|18200"] = 11400,
    ["target / Combo points / Edge opacity (%)|21000"] = 9400,
    ["target / Combo points / Edge size (px)|21000"] = 11800,
    ["target / Combo points / Fill height (% of the pip)|21000"] = 11400,
    ["target / Combo points / Fill opacity (%)|21000"] = 11400,
    ["target / Combo points / Hatch opacity (%)|21000"] = 11700,
    ["target / Combo points / Housing opacity (%)|21000"] = 11400,
    ["target / Combo points / Plate X (px)|21000"] = 11400,
    ["target / Combo points / Plate Y (px)|21000"] = 11400,
    ["target / Combo points / Plate edge opacity (%)|21000"] = 11400,
    ["target / Combo points / Plate edge size (px)|21000"] = 11800,
    ["target / Combo points / Plate fill height (% of the pip)|21000"] = 9400,
    ["target / Combo points / Plate fill opacity (%)|21000"] = 11400,
    ["target / Combo points / Plate hatch opacity (%)|21000"] = 11700,
    ["target / Combo points / Plate hatch spacing (px)|21000"] = 9700,
    ["target / Combo points / Plate housing opacity (%)|21000"] = 9400,
    ["target / Combo points / Plate shadow drop (px)|21000"] = 11800,
    ["target / Combo points / Plate shadow opacity (%)|21000"] = 9400,
    ["target / Combo points / Plate shadow spread (px)|21000"] = 9400,
    ["target / Combo points / Plate stroke opacity (%)|21000"] = 11800,
    ["target / Combo points / Plate stroke size (px)|21000"] = 12600,
    ["target / Combo points / Shadow drop (px)|21000"] = 11800,
    ["target / Combo points / Shadow opacity (%)|21000"] = 11400,
    ["target / Combo points / Shadow spread (px)|21000"] = 11400,
    ["target / Combo points / Stroke opacity (%)|21000"] = 11800,
    ["target / Combo points / Stroke size (px)|21000"] = 11800,
    ["target / Visibility / Opacity|14000"] = 9900,
    ["threat / Appearance / Accents|97000"] = 57000,
    ["threat / Appearance / Background|96000"] = 56800,
    ["threat / Appearance / Header text size|108000"] = 63300,
    ["threat / Appearance / Overall|98000"] = 57500,
    ["threat / Appearance / Primary corner weight|115000"] = 70200, -- measured 67200
    ["threat / Appearance / Primary reach|101000"] = 59300,
    ["threat / Appearance / Row text size|98000"] = 57300,
    ["threat / Appearance / Secondary corner weight|104000"] = 61000,
    ["threat / Layout / Scale %|14000"] = 9500,
    ["threat / Layout / Track height|98000"] = 57400,
    ["tooltips / General / Border opacity (%)|15000"] = 9900, -- measured 6900 with p3-tooltips merged
    ["tooltips / General / Border size (px)|15000"] = 9400, -- measured 6400 with p3-tooltips merged
    ["totems / Look / Edge opacity (%)|15000"] = 9400,
    ["totems / Look / Edge size (px)|15000"] = 9400,
    ["totems / Look / Glow opacity (%)|15000"] = 9400,
    ["totems / Look / Glow size (px)|15000"] = 9400,
    ["totems / Look / Shadow opacity (%)|15000"] = 9400,
    ["totems / Look / Shadow spread (px)|15000"] = 9400,
    ["totems / Look / Strip opacity (%)|15000"] = 9700,
    ["xp / Appearance / Background opacity|65000"] = 46600, -- measured 45600 with the experience bar's text colors, plus 2 percent
    ["xp / Appearance / Fill strength|59000"] = 41000, -- measured 40100 with the experience bar's text colors, plus 2 percent
    ["xp / Visibility / Glide (ms)|65000"] = 43900, -- measured 43000 with the experience bar's text colors, plus 2 percent
}

-- Set 2026-12-19 (p3-settings-controls review 1), each the worst of two sweeps plus about a
-- fifth and at least 3000 over it.
--   Raised: an opacity's drag now starts at 0 (fromZero), so its held frames include the one that
--   brings the hidden layer back into view. That frame lays the layer out again (a border's ring,
--   a bloom's or shadow's spread): player and target Border opacity measure about 815000 from 0
--   against about 330000 from a quarter, XP's Border opacity 58100 against 38400.
--   Lowered: rows that fell under half their budgets with the review's fixes, mostly 6400 to 7400
--   against 14000 and 15000.
local REVIEW1_BUDGET = {
    ["chat / Appearance / Border opacity|156000"] = 362600, -- measured 302100, was 156000
    ["chat / Appearance / Shadow opacity|130000"] = 261800, -- measured 240500 with the preview fitting the live tab row, was 237900
    ["focus / Health / Border opacity|147500"] = 382600, -- measured 318800, was 147500
    ["focus / Rail / Rail border opacity (%)|199000"] = 342500, -- measured 285400, was 199000
    ["pet / Health / Border opacity|103500"] = 125700, -- measured 104700, was 103500
    ["pet / Power / Power border opacity (%)|99500"] = 120200, -- measured 100100, was 99500
    ["player / Appearance / Bloom opacity|242000"] = 360000, -- measured 342800 with the live lanes on fixture facts, was 341800
    ["player / Appearance / Border opacity|331000"] = 985100, -- measured 820900, was 331000
    ["player / Appearance / Identity opacity|316000"] = 388000, -- measured 316500, was 316000; 380300 with last names on the samples
    ["player / Appearance / Power bloom opacity|228000"] = 312000, -- measured 260000, was 228000
    ["player / Appearance / Power rim opacity|270000"] = 598800, -- measured 499000, was 270000
    ["player / Appearance / Power shadow opacity|227000"] = 308600, -- measured 257100, was 227000
    ["player / Appearance / Shadow opacity|241000"] = 339300, -- measured 282700, was 241000
    ["target / Appearance / Bloom opacity|250000"] = 329100, -- measured 274200, was 250000
    ["target / Appearance / Border opacity|338000"] = 975900, -- measured 813200, was 338000
    ["target / Appearance / Power bloom opacity|234000"] = 300600, -- measured 250500, was 234000
    ["target / Appearance / Power rim opacity|273000"] = 600500, -- measured 500400, was 273000
    ["target / Appearance / Power shadow opacity|236000"] = 301600, -- measured 251300, was 236000
    ["target / Appearance / Shadow opacity|252000"] = 328400, -- measured 273600, was 252000
    ["targettarget / Health / Border opacity|138000"] = 308800, -- measured 257300, was 138000
    ["targettarget / Rail / Rail border opacity (%)|193000"] = 336000, -- measured 280000, was 193000
    ["xp / Appearance / Border opacity|66000"] = 48200, -- measured 45100 with one read of the pixel a placed piece
    ["xp / Appearance / Shadow opacity|66000"] = 71400, -- measured 70000 with the experience bar's text colors, plus 2 percent
    ["xp / Appearance / Tick opacity|65000"] = 64300, -- measured 63000 with the experience bar's text colors, plus 2 percent
    ["focus / Cast bar / Gap above|14500"] = 10100, -- measured 7100, was 14500
    ["meters / Appearance / Primary corner length|395000"] = 305800, -- measured 254800 with the sample's icons and header, was 235800
    ["party / Auras / Shadow spread|14000"] = 9500, -- measured 6500, was 14000
    ["party / Dispel / Square size|14000"] = 9500, -- measured 6500, was 14000
    ["party / Edges / Bloom softness|14000"] = 9500, -- measured 6500, was 14000
    ["party / Edges / Shadow softness|14000"] = 9500, -- measured 6500, was 14000
    ["party / Edges / Thickness|14000"] = 9500, -- measured 6500, was 14000
    ["party / General / Power height|14000"] = 9500, -- measured 6500, was 14000
    ["party / Health / Stripe spacing|14000"] = 9500, -- measured 6500, was 14000
    ["party / Power / Thickness|14000"] = 9500, -- measured 6500, was 14000
    ["party / Rail / Divider thickness|14000"] = 9500, -- measured 6500, was 14000
    ["party / Rail / Level size|14000"] = 9500, -- measured 6500, was 14000
    ["party / Rail / Name size|14000"] = 9500, -- measured 6500, was 14000
    ["party / States / Distance from body|14000"] = 9500, -- measured 6500, was 14000
    ["portraits / General / Edge thickness (px)|14000"] = 9600, -- measured 6600, was 14000
    ["raid / Auras / Icon count|14000"] = 9600, -- measured 6600, was 14000
    ["raid / Auras / Shadow spread|14000"] = 9600, -- measured 6600, was 14000
    ["raid / Dispel / Rim thickness|14000"] = 9600, -- measured 6600, was 14000
    ["raid / Edges / Bloom softness|14000"] = 9600, -- measured 6600, was 14000
    ["raid / Edges / Shadow softness|14000"] = 9600, -- measured 6600, was 14000
    ["raid / General / Width|14000"] = 9600, -- measured 6600, was 14000
    ["raid / Health / Line thickness|14000"] = 9600, -- measured 6600, was 14000
    ["raid / Health / Stripe spacing|14000"] = 9600, -- measured 6600, was 14000
    ["raid / Text / Percent size|14000"] = 9600, -- measured 6600, was 14000
    ["totems / Look / Shadow drop (px)|15000"] = 9500, -- measured 6500, was 15000
    ["totems / Look / Strip height (px)|15000"] = 9700, -- measured 6700, was 15000
    ["xp / Appearance / Bloom opacity|128000"] = 71000, -- measured 69600 with the experience bar's text colors, plus 2 percent
}

-- Budgets re-measured under D15 option A (docs/tasks/integrate-live.yaml): rows whose held frame
-- gained work from live-drag, the secondary previews or the header switch, keyed by the slider and
-- the budget each replaces. A row is a budget, or { budget, floor } where sliders sharing the name
-- differ in cost: floor is half the cheapest one's measure, in place of half the budget.
local D15_BUDGET = require("lag_budgets_d15")

-- The budget a check holds what to: its D15_BUDGET row, else its REVIEW1_BUDGET or FUSE_BUDGET
-- row, else budget. Then the floor under which it is a speed-up.
local function budgetOf(what, budget)
    local key = what .. "|" .. budget
    local b = REVIEW1_BUDGET[key] or FUSE_BUDGET[key] or budget
    local row = D15_BUDGET[what .. "|" .. b]
    if type(row) == "table" then return row[1], row[2] end
    b = row or b
    return b, b / 2
end

-- The focus target's page is the target of target's (WorkspaceTargetTarget.lua, WT.Page), at its budgets.
do
    local rows = {}
    for name, row in pairs(SLIDERS) do
        local own = name:match("^targettarget( / .*)$")
        if own then rows["focustarget" .. own:gsub("from target", "from focus"):gsub("target's top", "focus's top")] = { row[1], (budgetOf(name, row[2])), row[3] } end
    end
    for name, row in pairs(rows) do SLIDERS[name] = row end
end

-- The comic look's budgets, and the sliders it leaves off (lag_budgets_comic.lua), kept in FORMER for registerFormer.
local FORMER = {}
do
    local comic = require("lag_budgets_comic")
    for name, budget in pairs(comic.rests) do
        local row = SLIDERS[name]
        FORMER[name], SLIDERS[name] = { row[1], budget == true and row[2] or budget, row[3] }, nil
    end
    for name, budget in pairs(comic.budget) do
        local row = SLIDERS[name]
        SLIDERS[name] = { row and row[1] or "pinno", budget, row and row[3] or "" }
    end
end

-- Whether this file's world plays a druid in cat form from login (DRUID_CAT_FILES).
local druidCat = false

-- Retail's own budgets, where the measures above are not its own, and the sliders only it has (lag_budgets_retail.lua).
local RETAIL = os.getenv("PINNOUI_GAME") == "retail" and require("lag_budgets_retail") or nil
for name, row in pairs(RETAIL and RETAIL.rows or {}) do SLIDERS[name] = row end

-- LAG_MEASURE=1 prints each measure under the key lag_budgets_retail.lua keeps it by.
local measuring = os.getenv("LAG_MEASURE") ~= nil

local function budgetCheck(what, ticks, budget, problems)
    local floor
    local key = (druidCat and "cat: " or "") .. what .. "|" .. budget
    local own = RETAIL and RETAIL.budget[key]
    budget, floor = budgetOf(what, budget)
    if own then budget, floor = own, own / 2 end
    if measuring then print(("    MEASURE %s|%d|%d|%d"):format(key, ticks, budget, floor)) end
    if ticks > budget then
        problems[#problems + 1] = ("%s: %d Lua instructions in the worst held frame, budget %d"):format(what, ticks, budget)
    elseif ticks < floor then
        problems[#problems + 1] = ("%s: %d Lua instructions in the worst held frame, under half its budget %d:"
            .. " a real speed-up, lower the budget"):format(what, ticks, budget)
    end
end

local function departsFrom(name, key)
    local row = SLIDERS[name]
    return row ~= nil and (" " .. row[3] .. " "):find(" " .. key .. " ", 1, true) ~= nil
end

-- found: name -> what it showed, for each slider of module that showed departure key. Problems
-- for a name met but not listed for key, and for a listed name of this module, among those
-- tried, no longer met.
local function departures(key, module, tried, found, what, problems)
    local names = {}
    for name in pairs(found) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        if not departsFrom(name, key) then
            problems[#problems + 1] = ("%s: %s, not listed (%s)"):format(name, found[name], DEPARTS[key])
        end
    end
    for _, name in ipairs(tried) do
        if departsFrom(name, key) and not found[name] then
            problems[#problems + 1] = ("%s: no longer %s, remove '%s' from its SLIDERS row (%s)"):format(name, what,
                key, DEPARTS[key])
        end
    end
end

local PAGES = { "general", "profiles", "meters", "threat", "chat", "xp", "player", "target", "targettarget", "focus", "focustarget", "pet", "arena", "boss",
    "party", "portraits", "raid", "healermana", "actionbars", "cooldowns", "plates", "personal", "procs", "combattext", "allunits", "minimap", "databar", "datatexts", "buffs", "totems", "druidbars", "tooltips", "banners", "loot", "flight", "afk",
    "questtracker", "questjournal", "character", "bags", "npc", "auction", "life", "windows" }
if not RETAIL then     -- Forever has no bosses to show
    for i, page in ipairs(PAGES) do if page == "boss" then table.remove(PAGES, i) break end end
end

-- Whether this file's world turns the Target on: only a file that sweeps its page (register).
local targetOn = false

-- Whether this file's world turns the target of target on: only a file that sweeps its page.
local totOn = false

-- Whether this file's world turns the focus on: only a file that sweeps its page.
local focusOn = false

-- Whether this file's world turns the focus target on: only a file that sweeps its page.
local focusTargetOn = false

-- Whether this file's world turns the pet on: only a file that sweeps its page.
local petOn = false

-- Whether this file's world has three carriers and the PvP frames on: only a file that sweeps their page.
local arenaOn = false

-- Whether this file's world turns the boss frames on: only a file that sweeps their page.
local bossOn = false

-- Whether this file's world has Daylight UI's Character window open on its Skills page with
-- PinnoUI's windows on: only a file that sweeps the Windows page, so each change is measured
-- with the window dressed, its hooks and recorders live.
local windowsOn = false

local FRAME = 1 / 60
local HOOK_EVERY = 100

-- == The world ==

-- The first Lua caller above level, past Daylight UI's SafeReturn.
local function callerOf(DUI, level)
    while true do
        local i = debug.getinfo(level, "Sf")
        if not i then return nil end
        if i.what ~= "C" and i.func ~= DUI.SafeReturn then return i.source end
        level = level + 1
    end
end

-- PinnoUI on Daylight UI's chat and info panel, every write, hold, release and layout
-- counted in n; n.last lists the me.SetSetting calls. A plugin DUI:Set into a scope other than
-- PinnoUI's own is listed in n.dui, and the value it replaced, on its first write since
-- begin(n), is kept in n.prior.
local function world(module)
    local needs = ({ loot = { qol = true, skins = true }, flight = { qol = true }, cooldowns = { actionbars = true }, procs = { procs = true } })[module] or {}
    local dressed = windowsOn and module == "windows"
    local DUI, ns = stub.LoadPlugin({ module = true, chat = true, infopanel = true, login = false,
        qol = needs.qol, skins = needs.skins, procs = needs.procs, character = dressed or nil,
        actionbars = module == "totems" or needs.actionbars, before = function()
        _G.CHAT_FRAMES = { "ChatFrame1" }
        local cf = CreateFrame("ScrollingMessageFrame", "ChatFrame1", UIParent)
        cf.editBox = CreateFrame("EditBox", "ChatFrame1EditBox", UIParent)
        _G.DEFAULT_CHAT_FRAME = cf
        if druidCat then
            stub.units.player = { name = "Leafy", class = "DRUID", isPlayer = true, health = 620, maxHealth = 1000,
                pct = 62, mana = 300, maxMana = 500, power = 60, maxPower = 100, powerType = 3, powerToken = "ENERGY",
                maxPowers = { [4] = 5 },
                guid = "Player-1-0000LEAFY", level = 60 }
            stub.knownSpells[768] = true
            stub.knownSpells[5487] = true
        end

        if module == "totems" then require("abworld").world() end
        -- A druid in caster form, both his rows up.

        if module == "druidbars" then
            stub.units.player = { name = "Leafy", class = "DRUID", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, mana = 300,
                maxMana = 500, power = 0, maxPower = 100, powerType = 0, powerToken = "MANA", guid = "Player-1-0000LEAFY", level = 60 }
            stub.knownSpells[768], stub.knownSpells[5487] = true, true
        end

        -- The data bar is drawn only on a version its internals were checked against.

        if module == "databar" then stub.addonMeta.DaylightUI = { Version = "3.4" } end
        if dressed then

            -- A Daylight UI version the window dressing was checked against (Daylight.Windows.CHECKED).

            stub.addonMeta.DaylightUI = { Version = "3.4" }
            local CW = require("charworld")
            local skills = { CW.skill("Professions", { isHeader = true, skillID = 11 }) }
            for i = 1, 11 do
                skills[#skills + 1] = CW.skill("Skill " .. i, { skillID = 100 + i, skillLineCategoryID = 11,
                    rank = 10 * i, maxRank = 300 })
            end
            CW.world({ skills = skills, items = { Head = CW.item("Crown", { quality = 3 }) } })()
        end
    end })
    stub.FireEvent("PLAYER_LOGIN")

    -- A slider for one of Daylight UI's rows is marked: one path saves them all (slidersOf).

    local kinds = ns.WorkspaceTheirs.KINDS
    local slider = kinds.slider
    kinds.slider = function(row, card)
        local make = slider(row, card)
        return function(parent)
            local c = make(parent)
            c.theirs = true
            return c
        end
    end
    DUI:Set("InfoPanel", "meter.enabled", true)
    DUI:Set("InfoPanel", "threat.enabled", true)
    if module == "personal" then DUI:Set("UnitFrames", "personal.enabled", true) end
    if module == "druidbars" then
        DUI:Set("UnitFrames", "druid.enabled", true)
        ns.Daylight.SetOwn("druidBars.enabled", true)
    end
    if module == "databar" then
        DUI:Set("InfoPanel", "databar.enabled", true)
        ns.Daylight.SetOwn("databar.lineForm", "slanted")
    end

    -- The player module ships off; on here so its page is listed (pre-flight (o)). The Target
    -- ships off too and is on for the same reason in a file that sweeps its page.

    ns.mod.db.player.enabled = true
    ns.mod.db.target.enabled = targetOn
    ns.mod.db.targettarget.enabled = totOn
    ns.mod.db.focus.enabled = focusOn
    ns.mod.db.focustarget.enabled = focusTargetOn
    ns.mod.db.pet.enabled = petOn
    ns.mod.db.arena.enabled = arenaOn
    if RETAIL then ns.mod.db.boss.enabled = bossOn end

    -- A live Rare Elite target, so the Target's sliders are measured with both rails drawn.

    if targetOn then
        stub.units.target = { name = "Overlord Mok'Morokk", class = "WARRIOR", isPlayer = false, health = 64,
            maxHealth = 100, pct = 64, power = 30, maxPower = 100, powerType = 1, powerToken = "RAGE", level = 60,
            reaction = 2, classification = "rareelite", guid = "Creature-0-1-1-1-1-0000OVERLORD" }
    end
    stub.RunTimers()
    for _, engine in ipairs({ "Meter", "Threat", "ChatPanel", "XPBar", "Player" }) do
        if ns[engine] and ns[engine].Apply then ns[engine].Apply() end
    end
    if targetOn and ns.Player and ns.Player.Target then ns.Player.Target.Apply() end
    if totOn then
        stub.units.targettarget = { name = "Briscol", class = "SHAMAN", isPlayer = true, health = 800, maxHealth = 1000,
            pct = 80, mana = 400, maxMana = 500, powerType = 0, powerToken = "MANA", level = 60, reaction = 5,
            guid = "Player-1-0000ALLY" }
        ns.Player.TargetTarget.Apply()
    end
    if focusOn then
        stub.units.focus = { name = "Frostweaver", class = "MAGE", isPlayer = true, health = 740, maxHealth = 1000,
            pct = 74, mana = 610, maxMana = 1000, powerType = 0, powerToken = "MANA", level = 60, reaction = 5,
            guid = "Player-1-0000FOCUS" }
        ns.Player.Focus.Apply()
    end
    if focusTargetOn then
        stub.units.focustarget = { name = "Briscol", class = "SHAMAN", isPlayer = true, health = 800, maxHealth = 1000,
            pct = 80, mana = 400, maxMana = 500, powerType = 0, powerToken = "MANA", level = 60, reaction = 5,
            guid = "Player-1-0000ALLY" }
        ns.Player.FocusTarget.Apply()
    end
    if petOn then
        stub.units.pet = { name = "Duskfang", isPlayer = false, health = 860, maxHealth = 1000, pct = 86, power = 45,
            maxPower = 100, powerType = 2, powerToken = "FOCUS", level = 60, reaction = 5,
            guid = "Pet-0-1-1-1-1-0000DUSKFANG" }
        ns.Player.Pet.Apply()
    end
    if arenaOn then
        for i, class in ipairs({ "WARRIOR", "DRUID", "ROGUE" }) do
            stub.units["arena" .. i] = { name = "Carrier" .. i, class = class, isPlayer = true, enemy = true, health = 740, maxHealth = 1000,
                pct = 74, mana = 610, maxMana = 1000, powerType = 0, powerToken = "MANA", level = 60, reaction = 2,
                guid = "Player-1-0000ARENA" .. i }
        end
        ns.Player.Arena.Apply()
    end
    if bossOn then
        for i = 1, 3 do stub.units["boss" .. i] = require("boss_world").boss(i) end
        ns.Player.Boss.Apply()
    end
    if dressed then
        ns.mod.db.windows.enabled = true
        ns.Windows.Apply()
        ToggleCharacter(DUI.IS_RETAIL and "ReputationFrame" or "SkillsFrame")
        stub.RunTimers()
        DUI.Char.Follow.Tick()
        local L = (DUI.Char.window.pages.skills or {}).list     -- retail has no Skills page
        for _, r in ipairs(L and L.rows or {}) do
            if r.item and r.item.kind ~= "head" then
                r:GetScript("OnClick")(r)
                break
            end
        end
        assert(ns.Windows.State() == "on" and ns.Windows.Hooks().draw, "lag world: the Character window dressed")
    end
    stub.RunTimers()

    local n = { last = {}, dui = {}, prior = {} }
    local function wrap(t, name, key, count)
        local f = type(t) == "table" and t[name]
        if type(f) ~= "function" then return end
        t[name] = function(...)
            if not count or count(...) then n[key] = (n[key] or 0) + 1 end
            return f(...)
        end
    end
    wrap(ns.me, "Override", "override")
    wrap(ns.me, "StandIn", "standin")
    wrap(ns.API, "Off", "off")
    wrap(ns.me, "SetSetting", "public", function(scope, path, v)
        n.last[#n.last + 1] = { scope = scope, path = path, v = v }
        return true
    end)
    wrap(ns.Workspace, "Refresh", "refresh")
    -- While a slider is held, Workspace.Layout draws only the Settings Preview (heldDraw).
    wrap(ns.Workspace, "Layout", "full", function(live) return live ~= true and not ns.Controls.Dragging() end)
    wrap(ns.Controls, "Grid", "grid")
    wrap(ns.Daylight, "SettingInfo", "info")
    local set = DUI.Set
    DUI.Set = function(self, scope, path, v)
        local who = callerOf(DUI, 3)
        if who and H.IsPluginFile(who) then
            n.internal = (n.internal or 0) + 1
            if scope ~= "PinnoUI" then
                local key = tostring(scope) .. "|" .. tostring(path)
                if not n.prior[key] then n.prior[key] = { scope = scope, path = path, v = ns.API.GetSetting(scope, path) } end
                n.dui[#n.dui + 1] = { scope = scope, path = path, v = v }
            end
        end
        return set(self, scope, path, v)
    end
    return ns, DUI, n
end

local function zero(n)
    for k, v in pairs(n) do if type(v) == "number" then n[k] = 0 end end
    n.last = {}
end

-- A new gesture: forgets the Daylight UI writes of the last one.
local function begin(n)
    n.last, n.dui, n.prior = {}, {}, {}
end

-- Puts a gesture's values back: Daylight UI's public rows to their default, values the adapter
-- wrote into Daylight UI to what they held before, a PinnoUI value to v0. public lists the
-- gesture's me.SetSetting calls. Returns problems for a Daylight UI value not put back.
local function putBack(ns, n, public, set, v0)
    local reset, problems = {}, {}
    for _, x in ipairs(public) do
        local key = x.scope .. "|" .. x.path
        if not reset[key] then
            reset[key] = true
            ns.me.ResetSetting(x.scope, x.path)
        end
    end
    for _, p in pairs(n.prior) do
        ns.DUI:Set(p.scope, p.path, p.v)
        local now = ns.API.GetSetting(p.scope, p.path)
        if now ~= p.v then
            problems[#problems + 1] = ("Daylight UI's %s %s is %s after the sweep, %s before"):format(p.scope, p.path,
                tostring(now), tostring(p.v))
        end
    end
    if #public == 0 and next(n.prior) == nil then set(v0) end
    return problems
end

-- What the slider shows: its readout, drawn from the previewed value while held.
local function shown(c) return c.field:GetText() end
local function num(n, k) return n[k] or 0 end

-- Every value in t as path -> text, for a before and after comparison.
local function flatten(t, pre, out, seen)
    out, seen = out or {}, seen or {}
    if seen[t] then return out end
    seen[t] = true
    for k, v in pairs(t) do
        local p = pre .. tostring(k)
        if type(v) == "table" then flatten(v, p .. ".", out, seen) else out[p] = tostring(v) end
    end
    return out
end
local function changedKeys(a, b)
    local out = {}
    for k, v in pairs(b) do if a[k] ~= v then out[#out + 1] = k end end
    for k in pairs(a) do if b[k] == nil then out[#out + 1] = k end end
    table.sort(out)
    return out
end

-- == The client ==

-- One frame: the client's own resize while a StartSizing holds (client.hold), then every shown
-- OnUpdate. Returns the Lua instructions run by the plugin's OnUpdates and the size scripts the
-- resize fired.
--
-- LAG_SHARE=1 tells whose code the worst frame's work was asked by: "daylight" or "pinno", the fake game's widgets with whoever called them.
local sharing, shares = os.getenv("LAG_SHARE") ~= nil, { worst = 0 }

local function asker()
    for level = 3, 60 do
        local info = debug.getinfo(level, "S")
        if not info then return "test" end
        local file = info.source:gsub("\\", "/")
        if H.IsPluginFile(info.source) then return "pinno" end
        if file:find("/DaylightUI", 1, true) and not file:find("/tests/", 1, true) then return "daylight" end
    end
end

local function step(client)
    stub.Advance(FRAME)
    local ticks = 0
    local by = {}
    local function tick()
        ticks = ticks + 1
        if sharing then
            local who = asker() or "test"
            by[who] = (by[who] or 0) + 1
        end
    end
    local function counted(fn, ...)
        debug.sethook(tick, "", HOOK_EVERY)
        local ok, problem = pcall(fn, ...)
        debug.sethook()
        if not ok then error(problem, 0) end
    end
    local hold = client and client.hold
    if hold then
        local f = hold.frame
        local k = f:GetEffectiveScale()
        local x, y = GetCursorPosition()
        local w, h = hold.w + (x - hold.x) / k, hold.h + (hold.y - y) / k
        if w ~= f:GetWidth() or h ~= f:GetHeight() then
            f:SetSize(w, h)
            local fn = f:GetScript("OnSizeChanged")
            if fn then counted(fn, f, w, h) end
        end
    end
    for _, d in ipairs(H.OnUpdateFrames()) do
        if d.frame.__scripts.OnUpdate == d.fn then
            if d.ours then counted(d.fn, d.frame, FRAME) else d.fn(d.frame, FRAME) end
        end
    end
    if ticks > shares.worst then shares.worst, shares.by = ticks, by end
    return ticks * HOOK_EVERY
end

-- Runs fn with the compiler off: compiled code skips the count hook.
local function interpreted(fn)
    local compiler = rawget(_G, "jit")
    if compiler then
        compiler.off()
        compiler.flush()
    end
    local down = rawget(_G, "IsMouseButtonDown")
    local ok, problem = pcall(fn)
    _G.IsMouseButtonDown = down
    if compiler then compiler.on() end
    if not ok then error(problem, 0) end
end

local function button(held) _G.IsMouseButtonDown = function() return held end end

-- == Pages and sliders ==

local function openTab(ns, module, tab)
    ns.Workspace.Open(module)
    ns.Workspace.SelectTab(tab)
end

-- Every slider on a module's pages: { tab, row, col, name }. only: the tab numbers to read (a set),
-- or nil for every tab. steppers: the steppers too (they have a number box and no track).
-- Of Daylight UI's rows (Workspace.Row) a tab gives the first that takes input: one path saves and draws them all, and
-- all_settings_save.lua sets every one.
local function slidersOf(ns, module, only, steppers)
    local out = {}
    ns.Workspace.Open(module)
    local tabs = T.sections(ns.Workspace.Window())
    local function read(tab)
        openTab(ns, module, tab)
        local tabName = tabs[tab].text and tabs[tab].text:GetText() or tostring(tab)
        local sampled = false
        for r, row in ipairs(ns.Workspace.Window().page.rows or {}) do
            for col, c in ipairs(row.controls or {}) do
                local skip = type(c) == "table" and c.theirs and (sampled or c.o.hidden() or c.o.disabled())
                if type(c) == "table" and c.theirs and not skip then sampled = true end
                if type(c) == "table" and not skip and ((c.kind == "slider" and c.hit) or (steppers and c.kind == "stepper")) then
                    out[#out + 1] = { tab = tab, row = r, col = col,
                        name = ("%s / %s / %s"):format(module, tabName, c.label and T.label(c) or "?") }
                end
            end
        end
    end
    for tab = 1, #tabs do
        if not only or only[tab] then read(tab) end
    end
    return out, #tabs
end

-- The names of a module's tabs in only (a set of tab numbers), or every tab's.
local function tabNames(ns, module, only)
    ns.Workspace.Open(module)
    local out = {}
    for tab, b in ipairs(T.sections(ns.Workspace.Window())) do
        if not only or only[tab] then out[#out + 1] = b.text and b.text:GetText() or tostring(tab) end
    end
    return out
end

local function control(ns, module, s)
    openTab(ns, module, s.tab)
    return ns.Workspace.Window().page.rows[s.row].controls[s.col]
end

-- Puts the pointer at frac of the slider's track. The fake game resolves no anchors, so the
-- track's edges are given as the client would report them: its left 100 px from the screen's,
-- its width the span between its two anchors.
local function onTrack(c, frac)
    local hit = c.hit
    if hit:GetLeft() == nil then hit.GetLeft = function() return 100 end end
    if (hit:GetWidth() or 0) <= 0 and hit:GetNumPoints() >= 2 then
        local _, a, _, x1 = hit:GetPoint(1)
        local _, b, _, x2 = hit:GetPoint(2)
        if a == b and x2 > x1 then hit.GetWidth = function() return x2 - x1 end end
    end
    stub.cursorPos = { (hit:GetLeft() + frac * hit:GetWidth()) * hit:GetEffectiveScale(), 500 }
end

-- How far the moving pointer travels: at least three steps of the range, at most half of it.
local function travel(o)
    local range = (o.max or 1) - (o.min or 0)
    local step = (o.step and o.step > 0) and o.step or range / 100
    return math.min(0.5, math.max(0.1, 3 * step / range))
end

-- Whether a slider is an opacity from 0. Its drag starts at 0, so the held frames include the one
-- that brings a hidden layer back into view (0 to about 5%), its costliest. Codex review 1 of
-- p3-settings-controls measured XP's Border opacity at 58000 from 0 against 38400 from a quarter.
local function fromZero(name, o)
    return (o.min or 0) == 0 and type(name) == "string" and name:lower():find("opacity", 1, true) ~= nil
end

-- Where the gesture starts on the track: 0 for an opacity (fromZero), else a quarter in; a tenth
-- in when the drag from there would end on the value the slider holds (its default), so every
-- drag commits a change.
local function startOf(o, v0, name)
    local lo, hi = o.min or 0, o.max or 1
    local step = (o.step and o.step > 0) and o.step or (hi - lo) / 100
    -- A finish half a step from the value rounds either way by float error, so it counts as on it.
    local function lands(at)
        local finish = lo + (at + travel(o)) * (hi - lo)
        return type(v0) == "number" and math.abs(finish - v0) <= step / 2 + 1e-9
    end
    if fromZero(name, o) and not lands(0) then return 0 end
    if lands(0.25) then return 0.1 end
    return 0.25
end

local function pageCount(win)
    local count = 0
    for _ in pairs(win.pages) do count = count + 1 end
    return count
end

-- == One slider ==

-- Holds and drags one slider. Returns its record, or nil when it takes no input.
local function sweep(ns, n, module, s)
    local c = control(ns, module, s)
    local win, o = ns.Workspace.Window(), c.o
    if (o.disabled and o.disabled()) or (o.hidden and o.hidden()) or not c.hit:IsVisible() then return nil end
    local r = { name = s.name, problems = {}, writes = 0, changes = 0, worst = 0, held = {} }
    shares = { worst = 0, by = {} }
    local function bad(text) r.problems[#r.problems + 1] = s.name .. ": " .. text end
    local function hold()
        for _, k in ipairs({ "override", "off", "standin", "full" }) do r.held[k] = (r.held[k] or 0) + num(n, k) end
    end

    n.info = 0
    local v0 = o.get()
    -- A slider bound by Workspace.Consumed reads Daylight UI's row for its value.
    local consumed = num(n, "info") > 0
    begin(n)
    local sets, set = 0, o.set
    o.set = function(...) sets = sets + 1; return set(...) end
    -- A control with o.hold writes through the binding it gives at the gesture's start.
    local hold0 = o.hold
    if hold0 then
        o.hold = function()
            local h = hold0()
            if type(h) == "table" and h.set then
                local hs = h.set
                h.set = function(...) sets = sets + 1; return hs(...) end
            end
            return h
        end
    end
    local pages = pageCount(win)
    local public = {}
    local function took() for _, x in ipairs(n.last) do public[#public + 1] = x end end

    -- Down at the start: the click jumps there.
    local start = s.at or startOf(o, v0, s.name)
    zero(n)
    button(true)
    onTrack(c, start)
    c.hit:GetScript("OnMouseDown")(c.hit, "LeftButton")
    hold()
    took()
    r.writes = sets

    -- A still pointer: nothing at all.
    zero(n)
    sets = 0
    local store0 = flatten(ns.mod.db, "")
    for _ = 1, 60 do step() end
    local moved = changedKeys(store0, flatten(ns.mod.db, ""))
    local still = sets + num(n, "public") + num(n, "internal") + num(n, "refresh")
    if still > 0 or #moved > 0 then
        bad(("repeated writes with a still pointer: %d over 60 frames (set %d, me.SetSetting %d, plugin DUI:Set %d,"
            .. " Workspace.Refresh %d; stored keys changed: %s)"):format(still, sets, num(n, "public"), num(n, "internal"),
            num(n, "refresh"), #moved > 0 and table.concat(moved, ", ") or "none"))
    end
    hold()
    r.writes = r.writes + sets
    took()

    -- A moving pointer: at most one write a frame, and none while the value stays. A frame
    -- changes the value when the readout or the stored value changes, so a build that previews
    -- while held and stores on release is measured too.
    local readout = shown(c)
    local far = travel(o)
    local twice, idle = 0, 0
    r.unstored = 0
    for i = 1, 60 do
        onTrack(c, start + far * i / 60)
        zero(n)
        sets = 0
        local before, beforeShown = o.get(), shown(c)
        local ticks = step()
        if ticks > r.worst then r.worst, r.by = ticks, shares.by end
        r.writes = r.writes + sets
        took()
        if o.get() ~= before or shown(c) ~= beforeShown then
            r.changes = r.changes + 1
            if sets > 1 or num(n, "public") > 1 or num(n, "internal") > 1 then twice = twice + 1 end
            if sets == 0 then r.unstored = r.unstored + 1 end
        elseif sets + num(n, "public") + num(n, "internal") + num(n, "refresh") > 0 then
            idle = idle + 1
        end
        hold()
    end
    if idle > 0 then bad(("repeated writes: %d moving frames wrote with the value unchanged"):format(idle)) end
    if twice > 0 then bad(("repeated writes: %d frames wrote one changed value more than once"):format(twice)) end
    if r.changes == 0 then bad("the drag never changed the value: the sweep measured nothing") end
    if r.changes > 0 and shown(c) == readout then bad("the readout did not follow the drag (live preview)") end
    if r.held.override + r.held.off + r.held.standin > 0 then
        bad(("Override %d, Release (API.Off) %d, StandIn %d while held"):format(r.held.override, r.held.off,
            r.held.standin))
    end
    if pageCount(win) ~= pages then bad(("%d pages built while held"):format(pageCount(win) - pages)) end

    -- Release: the drag stops, and the stored value, drawn fresh, shows what the slider showed at
    -- the last held frame.
    local drawn = shown(c)
    zero(n)
    sets = 0
    button(false)
    r.release = 0
    if c.hit:IsVisible() then
        local ticks = 0
        debug.sethook(function() ticks = ticks + 1 end, "", HOOK_EVERY)
        local ok, problem = pcall(c.hit:GetScript("OnMouseUp"), c.hit, "LeftButton")
        debug.sethook()
        if not ok then error(problem, 0) end
        r.release = ticks * HOOK_EVERY
    end
    r.writes = r.writes + sets
    r.released = sets
    took()
    if c.hit:GetScript("OnUpdate") ~= nil then bad("the drag still runs after mouse up") end
    c:Refresh()
    if shown(c) ~= drawn then
        bad(("showed %s at the last held frame, but the stored value reads %s after release"):format(tostring(drawn),
            tostring(shown(c))))
    end

    -- Who owns the value, from where the drag wrote it.
    r.kind = consumed and "daylight" or (#n.dui > 0 and "internal") or "pinno"
    local last = public[#public]
    if r.kind == "daylight" and not last then bad("bound to Daylight UI, but the drag never reached me.SetSetting") end
    if last and ns.API.GetSetting(last.scope, last.path) ~= last.v then
        bad(("Daylight UI holds %s for %s %s, the drag wrote %s"):format(tostring(ns.API.GetSetting(last.scope, last.path)),
            last.scope, last.path, tostring(last.v)))
    end
    local wrote = n.dui[#n.dui]
    if wrote then r.target = wrote.scope .. " " .. wrote.path end
    if r.kind == "internal" and ns.API.GetSetting(wrote.scope, wrote.path) ~= wrote.v then
        bad(("Daylight UI holds %s for %s %s, the drag wrote %s through the adapter"):format(
            tostring(ns.API.GetSetting(wrote.scope, wrote.path)), wrote.scope, wrote.path, tostring(wrote.v)))
    end

    -- Live for every slider: no more writes than value changes, plus the click.
    if r.writes > r.changes + 1 then
        bad(("repeated writes: %d in one gesture for %d value changes"):format(r.writes, r.changes))
    end

    -- Back as it was.
    for _, p in ipairs(putBack(ns, n, public, set, v0)) do bad(p) end
    o.set, o.hold = set, hold0
    return r
end

-- A slider hidden mid-drag, by a tab change or by closing Settings, while the button comes up.
-- Returns what is wrong once it is back, or nil, and the problems putting its value back.
local function hiddenMidDrag(ns, n, module, s, away)
    local c = control(ns, module, s)
    local o = c.o
    local v0 = o.get()
    begin(n)
    button(true)
    onTrack(c, 0.25)
    c.hit:GetScript("OnMouseDown")(c.hit, "LeftButton")
    for i = 1, 5 do
        onTrack(c, 0.25 + 0.05 * i)
        step()
    end
    local last = shown(c)
    away()
    -- The button comes up while the slider is hidden: its OnMouseUp never comes.
    button(false)
    for _ = 1, 5 do step() end
    control(ns, module, s)
    c:Refresh()
    local back = shown(c)
    onTrack(c, 0.9)
    for _ = 1, 10 do step() end
    local running, now = c.hit:GetScript("OnUpdate") ~= nil, shown(c)
    if running then c.hit:GetScript("OnMouseUp")(c.hit, "LeftButton") end
    local restored = putBack(ns, n, n.last, o.set, v0)
    if back ~= last then
        return ("stores %s once hidden, the last value shown was %s"):format(tostring(back), tostring(last)), restored
    end
    if running or now ~= back then
        return ("still dragging once back with the button up (OnUpdate %s, readout %s -> %s)"):format(
            running and "running" or "stopped", tostring(back), tostring(now)), restored
    end
    return nil, restored
end

-- Whether a slider takes input on its page now.
local function takesInput(ns, module, s)
    local c = control(ns, module, s)
    local o = c.o
    return not ((o.disabled and o.disabled()) or (o.hidden and o.hidden()) or not c.hit:IsVisible())
end

-- == Slider checks ==

-- pass (optional): { setup = fn(ns), rows = a SLIDERS-shaped table }. The sweep then runs after
-- setup and drags only the sliders rows names, against their rows.
local function sweepModule(module, only, pass, part)
    local ns, _, n = world(module)
    local rows = pass and pass.rows or SLIDERS
    if pass then pass.setup(ns) end

    -- The default tab fills its room, so the gap under it has no range: a lower one gives it some.

    if module == "chat" and not pass then ns.ChatPanel.Set(ns.ChatPanel.RAIL_PREFIX .. "tab", 18) end
    local records, problems, tried, full, release = {}, {}, {}, {}, {}
    local list, tabs, elsewhere = nil, nil, {}
    interpreted(function()
        list, tabs = slidersOf(ns, module, only)
        for i, s in ipairs(list) do
            local here = not part or (i - part[1]) % part[2] == 0
            if not here then elsewhere[s.name] = true end
            local r = here and (not pass or rows[s.name]) and sweep(ns, n, module, s) or nil
            if r then
                records[#records + 1] = r
                tried[#tried + 1] = r.name
                for _, p in ipairs(r.problems) do problems[#problems + 1] = p end
                if (r.held.full or 0) > 0 then
                    full[r.name] = ("Settings laid out in full %d times while held"):format(r.held.full)
                end
                if r.unstored > 0 or r.released > 0 then
                    release[r.name] = ("%d changed values not stored as drawn, %d writes on release: the"
                        .. " contract stores each as it is drawn (D15)"):format(r.unstored, r.released)
                end
                local row = rows[r.name]
                if not row then
                    problems[#problems + 1] = ("%s: not in SLIDERS; give it a row with its kind (%s), a budget (worst"
                        .. " frame %d) and its departures"):format(r.name, r.kind, r.worst)
                else
                    if row[1] ~= r.kind then
                        problems[#problems + 1] = ("%s: classed %s in SLIDERS, but the drag wrote it as %s"):format(r.name,
                            row[1], r.kind)
                    end
                    budgetCheck(r.name, r.worst, row[2], problems)
                    if RELEASE[r.name] then budgetCheck(r.name .. " (release)", r.release, RELEASE[r.name], problems) end
                end
            end
        end
    end)
    ns.Workspace.Close()
    local met = {}
    for _, name in ipairs(tried) do met[name] = true end
    local swept = tabNames(ns, module, only)
    ns.Workspace.Close()
    for name in pairs(rows) do
        local mine = false
        for _, tabName in ipairs(swept) do
            if name:find(module .. " / " .. tabName .. " / ", 1, true) == 1 then mine = true end
        end
        for _, prefix in ipairs(RETAIL and RETAIL.absent or {}) do
            if name:find(prefix, 1, true) == 1 then mine = false end
        end
        if mine and not met[name] and not elsewhere[name] then
            problems[#problems + 1] = name .. ": in SLIDERS, but no such slider takes input"
        end
    end
    departures("relayout", module, tried, full, "laid out in full while held", problems)
    departures("release", module, tried, release, "storing a value later than it draws it", problems)
    T.truthy(tabs > 0, module .. ": Settings shows its tabs")
    print(("  drag %s: %d sliders, %d take input"):format(module, #list, #records))
    for _, r in ipairs(records) do
        print(("    %s: %s%s, %d writes for %d changes, worst frame %d of %s"):format(r.name, r.kind,
            r.target and " (" .. r.target .. ")" or "", r.writes, r.changes, r.worst,
            rows[r.name] and tostring(rows[r.name][2]) or "none"))
        if sharing and r.worst > 0 then
            print(("    SHARE %s|%d|daylight %d%%"):format(r.name, r.worst, ((r.by or {}).daylight or 0) * HOOK_EVERY * 100 / r.worst))
        end
    end
    table.sort(problems)
    T.eq(table.concat(problems, "\n  "), "", module .. ": held slider drags")
    return records
end

-- entries: { module, only (a set of tab numbers or nil), what (the tabs, for the test's name) }.
local function registerSweeps(entries)
    for _, e in ipairs(entries) do
        local module, only, part = e[1], e[2], e.part
        local suffix = part and (" (part " .. part[1] .. " of " .. part[2] .. ")") or ""
        T.test("lag drag: every slider on the " .. module .. " pages" .. e[3] .. ", held still and dragged, writes once per"
            .. " change in budget" .. suffix, function()
            sweepModule(module, only, nil, part)
        end)
    end
end

-- The sliders in rows on module's pages with apply(ns) choosing the look they need: each takes
-- input and passes the same checks as a SLIDERS row, once on release, in budget. what names the
-- look in messages.
local function lookSweep(module, rows, apply, what)
    local ns, _, n = world(module == "databar" and module or nil)
    apply(ns)
    local problems, met = {}, {}
    interpreted(function()
        for _, s in ipairs((slidersOf(ns, module))) do
            local row = rows[s.name]
            local r = row and sweep(ns, n, module, s)
            if r then
                met[s.name] = true
                for _, p in ipairs(r.problems) do problems[#problems + 1] = p end
                if (r.held.full or 0) > 0 then
                    problems[#problems + 1] = ("%s: Settings laid out in full %d times while held"):format(r.name, r.held.full)
                end
                if r.unstored > 0 or r.released > 0 then
                    problems[#problems + 1] = ("%s: %d changed values not stored as drawn, %d writes on release"):format(
                        r.name, r.unstored, r.released)
                end
                if row[1] ~= r.kind then
                    problems[#problems + 1] = ("%s: classed %s, but the drag wrote it as %s"):format(r.name, row[1], r.kind)
                end
                budgetCheck(r.name, r.worst, row[2], problems)
                print(("    %s (%s): %s, %d writes for %d changes, worst frame %d of %d"):format(r.name, what, r.kind,
                    r.writes, r.changes, r.worst, row[2]))
            end
        end
    end)
    ns.Workspace.Close()
    for name in pairs(rows) do
        if not met[name] then problems[#problems + 1] = name .. ": takes no input on the " .. what .. " look" end
    end
    table.sort(problems)
    T.eq(table.concat(problems, "\n  "), "", module .. " on the " .. what .. " look: held slider drags")
end

-- The page shows a text's own sliders with that text selected.
local function selectAmount(ns)
    ns.WorkspacePlayer.SelectText("amount")
    stub.RunTimers()
end

-- An icon edge's opacity is its own only in a color of its own.
local function customEdge(ns)
    ns.Daylight.SetOwn("buffs.edgeSource", "custom")
    stub.RunTimers()
end

-- The housing's sliders rest under Paper tags, the totem timers' first look.
local function housing(ns)
    ns.Daylight.SetOwn("totems.look", "graphite")
    stub.RunTimers()
end

local FORMER_SETUP = { player = selectAmount, buffs = customEdge, totems = housing }

-- The sliders the comic look leaves off, on the look before it (former_look.lua).
local function registerFormer(pages)
    require("former_look").Use()
    for _, module in ipairs(pages) do
        T.test("lag drag: every slider on the " .. module .. " pages that the comic look leaves off, on the look before it", function()
            targetOn, totOn, focusOn = module == "target", module == "targettarget", module == "focus"
            petOn, arenaOn, focusTargetOn, windowsOn = module == "pet", module == "arena", module == "focustarget", module == "windows"
            local rows = {}
            for name, row in pairs(FORMER) do if name:find(module .. " / ", 1, true) == 1 then rows[name] = row end end
            sweepModule(module, nil, { rows = rows, setup = FORMER_SETUP[module] or function() end })
        end)
    end
end

local function classicSweep()
    lookSweep("xp", CLASSIC_SLIDERS, function(ns) ns.XPBar.Set("look", "classic") end, "classic")
end

local function currentSweep()
    lookSweep("xp", CURRENT_SLIDERS, function(ns) ns.XPBar.Set("look", "current") end, "former")
end

local function databarSweep()
    lookSweep("databar", DATABAR_SLIDERS, function(ns)
        ns.Daylight.SetOwn("databar.look", "daylight")
        stub.RunTimers()
    end, "Daylight UI's")
end

local function tonalChatSweep()
    lookSweep("chat", TONAL_CHAT_SLIDERS, function(ns) ns.ChatPanel.Set("look", "tonal") end, "header band")
end

-- The sliders in rows with apply(ns) choosing the look they need, hidden mid-drag by a tab
-- change and by closing Settings: each stops dragging, as registerHidden checks the others.
local function lookHidden(module, rows, apply, what)
    local ns, _, n = world()
    apply(ns)
    local problems, met, tried = {}, {}, 0
    interpreted(function()
        local list, tabs = slidersOf(ns, module)
        for _, s in ipairs(list) do
            if rows[s.name] and takesInput(ns, module, s) then
                met[s.name], tried = true, tried + 1
                local function try(way, away)
                    local wrong, restored = hiddenMidDrag(ns, n, module, s, away)
                    if wrong then problems[#problems + 1] = s.name .. " (" .. way .. "): " .. wrong end
                    for _, p in ipairs(restored) do problems[#problems + 1] = s.name .. " (" .. way .. "): " .. p end
                end
                if tabs >= 2 then try("tab change", function() openTab(ns, module, s.tab == 1 and 2 or 1) end) end
                try("Settings closed", function() ns.Workspace.Close() end)
            end
        end
    end)
    ns.Workspace.Close()
    for name in pairs(rows) do
        if not met[name] then problems[#problems + 1] = name .. ": takes no input on the " .. what .. " look" end
    end
    table.sort(problems)
    print(("  drag %s hidden mid-drag on the %s look: %d sliders tried"):format(module, what, tried))
    T.eq(table.concat(problems, "\n  "), "", module .. " on the " .. what .. " look: a slider hidden mid-drag")
end

-- The details window's own look (D23): its sliders take input only once Details look is Its own.
local DETAIL_SLIDERS = {
    ["meters / Details window / Row text size"] = { "pinno", 362000, "" },
    ["meters / Details window / Value text size"] = { "pinno", 362000, "" },
    ["meters / Details window / Label text size"] = { "pinno", 362000, "" },
    ["meters / Details window / Player name opacity"] = { "pinno", 363000, "" },
    ["meters / Details window / Label opacity"] = { "pinno", 362000, "" },
    ["meters / Details window / Tab and mark opacity"] = { "pinno", 365000, "" },
    ["meters / Details window / Row height"] = { "pinno", 364000, "" },
    ["meters / Details window / Row spacing"] = { "pinno", 445000, "" },
    ["meters / Details window / Row well opacity"] = { "pinno", 362000, "" },
    ["meters / Details window / Fill opacity"] = { "pinno", 361000, "" },
    ["meters / Details window / Row text opacity"] = { "pinno", 361000, "" },
    ["meters / Details window / Edge emphasis"] = { "pinno", 361000, "" },
    ["meters / Details window / Body opacity"] = { "pinno", 364000, "" },
    ["meters / Details window / Border opacity"] = { "pinno", 423000, "" },
    ["meters / Details window / Border size"] = { "pinno", 376000, "" },
    ["meters / Details window / Shadow opacity"] = { "pinno", 397000, "" },
    ["meters / Details window / Header line opacity"] = { "pinno", 361000, "" },
    ["meters / Details window / Overall"] = { "pinno", 373000, "" },
}
local function detailSweep()
    lookSweep("meters", DETAIL_SLIDERS, function(ns) ns.MeterDetails.Set("look", "own") end, "details window's own")
end

local function tonalChatHidden()
    lookHidden("chat", TONAL_CHAT_SLIDERS, function(ns) ns.ChatPanel.Set("look", "tonal") end, "header band")
end

-- The meter's sliders that predate Study 038, dragged on the 009 looks (the panel, Thin Track,
-- the Personal Readout) against their budgets from before it. SLIDERS holds the outlined look's.
local NINE_SLIDERS = {
    ["meters / Layout / Scale %"] = { "pinno", 14000, "" },
    ["meters / Layout / Row height"] = { "pinno", 198800, "" },
    ["meters / Layout / Row spacing"] = { "pinno", 198700, "" },
    ["meters / Layout / Track height"] = { "pinno", 198600, "" },
    ["meters / Appearance / Row text size"] = { "pinno", 198800, "" },
    ["meters / Appearance / Value text size"] = { "pinno", 198500, "" },
    ["meters / Appearance / Header text size"] = { "pinno", 210600, "" },
    ["meters / Appearance / Total label size"] = { "pinno", 201000, "" },
    ["meters / Appearance / Total size"] = { "pinno", 201200, "" },
    ["meters / Appearance / Share label size"] = { "pinno", 200500, "" },
    ["meters / Appearance / Share size"] = { "pinno", 194000, "" }, -- measured 190200 with the readout's own colors, plus 2 percent
    ["meters / Appearance / Your total label opacity"] = { "pinno", 228000, "" },
    ["meters / Appearance / Your total value opacity"] = { "pinno", 228000, "" },
    ["meters / Appearance / Group share label opacity"] = { "pinno", 228000, "" },
    ["meters / Appearance / Group share value opacity"] = { "pinno", 228000, "" },
    ["meters / Appearance / Line under totals opacity"] = { "pinno", 228000, "" },
    ["meters / Appearance / Edge emphasis"] = { "pinno", 196200, "" },
    ["meters / Appearance / Primary reach"] = { "pinno", 199300, "" },
    ["meters / Appearance / Secondary reach"] = { "pinno", 199300, "" },
    ["meters / Appearance / Primary corner length"] = { "pinno", 395000, "" },
    ["meters / Appearance / Secondary corner length"] = { "pinno", 199100, "" },
    ["meters / Appearance / Primary corner weight"] = { "pinno", 480000, "" }, -- measured 399600 with the sample's icons and header, was 315000
    ["meters / Appearance / Secondary corner weight"] = { "pinno", 201800, "" },
    ["meters / Appearance / Overall"] = { "pinno", 194800, "" }, -- measured 190900 with the readout's own colors, plus 2 percent
    ["meters / Appearance / Background"] = { "pinno", 195400, "" },
    ["meters / Appearance / Supporting"] = { "pinno", 195400, "" },
    ["meters / Appearance / Accents"] = { "pinno", 195900, "" },
}
-- The threat window's sliders that predate Study 038, dragged on its old look (the 009 panel, Thin
-- Track, free) against their budgets from before it. SLIDERS holds the outlined look's.
local THREAT_NINE_SLIDERS = {
    ["threat / Layout / Scale %"] = { "pinno", 14000, "" },
    ["threat / Layout / Row height"] = { "pinno", 100000, "" },
    ["threat / Layout / Row spacing"] = { "pinno", 98000, "" },
    ["threat / Layout / Track height"] = { "pinno", 98000, "" },
    ["threat / Appearance / Row text size"] = { "pinno", 98000, "" },
    ["threat / Appearance / Value text size"] = { "pinno", 98000, "" },
    ["threat / Appearance / Header text size"] = { "pinno", 108000, "" },
    -- Lowered 2026-12-20 (p3-preview-scale): the preview's placement skips a frame already in
    -- its place, 800 fewer, which put 49700 under half of 98000. Measure 48900 plus a fifth.
    ["threat / Appearance / Edge emphasis"] = { "pinno", 60400, "" }, -- measured 59200 with the chat, quest and minimap fixes, plus 2 percent
    ["threat / Appearance / Primary reach"] = { "pinno", 101000, "" },
    ["threat / Appearance / Secondary reach"] = { "pinno", 101000, "" },
    ["threat / Appearance / Primary corner length"] = { "pinno", 147500, "" },
    ["threat / Appearance / Secondary corner length"] = { "pinno", 101000, "" },
    ["threat / Appearance / Primary corner weight"] = { "pinno", 115000, "" },
    ["threat / Appearance / Secondary corner weight"] = { "pinno", 104000, "" },
    ["threat / Appearance / Overall"] = { "pinno", 98000, "" },
    ["threat / Appearance / Background"] = { "pinno", 96000, "" },
    ["threat / Appearance / Supporting"] = { "pinno", 96000, "" },
    ["threat / Appearance / Accents"] = { "pinno", 97000, "" },
}
local THREAT_NINE_PASS = { rows = THREAT_NINE_SLIDERS, setup = function(ns)
    for _, kv in ipairs({ { "windowStyle", "panel" }, { "rowStyle", "thin" }, { "dock", "free" } }) do
        ns.Threat.Set(kv[1], kv[2])
    end
    stub.RunTimers()
end }

local NINE_PASS = { rows = NINE_SLIDERS, setup = function(ns)
    for _, kv in ipairs({ { "windowStyle", "panel" }, { "rowStyle", "thin" }, { "headerStyle", "readout" } }) do
        ns.Meter.Set("main", kv[1], kv[2])
    end
    stub.RunTimers()
end }

-- The Porcelain stops' sliders, off in place under the material looks: a pass of their own with
-- the power look set to the stops (docs/tasks/p1-power.yaml), on the player's Appearance tab.
local PORCELAIN_SLIDERS = {
    ["player / Appearance / Power depth"] = { "pinno", 228000, "" },
    ["player / Appearance / Power border from"] = { "pinno", 225000, "" },
    ["player / Appearance / Power border opacity"] = { "pinno", 15000, "" },
}
local PORCELAIN_PASS = { rows = PORCELAIN_SLIDERS, setup = function(ns)
    assert(ns.Player.Set("power.look", "porcelain"), "the Porcelain stops look")
    stub.RunTimers()
end }

-- The strip's own pieces' sliders, off in place until their piece is on: a pass under look D
-- with the bridge on.
local PIECE_SLIDERS = {}
for _, label in ipairs({ "Power bridge opacity", "Power bridge thickness (px)", "Power bridge line opacity",
    "Power bridge line thickness (px)", "Power inset from top (px)", "Power inset height (px)", "Power inner glow opacity",
    "Power inner glow softness", "Power lit edge opacity", "Power lit edge thickness (px)" }) do
    PIECE_SLIDERS["player / Appearance / " .. label] = { "pinno", 15000, "" }
end
local PIECE_PASS = { rows = PIECE_SLIDERS, setup = function(ns)
    assert(ns.Player.Set("power.look", "D"), "look D")
    assert(ns.Player.Set("power.bridge.on", true), "the bridge on")
    stub.RunTimers()
end }

-- The 17 player sliders whose budgets the identity rail raised, at their budgets from before the
-- rail (commit a0eca4d): a pass of their own with the rail off (docs/tasks/p1-player-rail.yaml,
-- corrections). With the rail off the frame does the work it did before, so the former budgets
-- hold; SLIDERS keeps the raised ones for the rail on.
local RAIL_OFF_SLIDERS = {
    ["player / Appearance / Ghost wait"] = { "pinno", 215000, "" },
    ["player / Appearance / Identity weight (px)"] = { "pinno", 298000, "" },
    ["player / Appearance / Size"] = { "pinno", 14000, "" },
    ["player / Appearance / Text opacity"] = { "pinno", 14000, "" },
    ["player / Appearance / X"] = { "pinno", 255000, "" },
    ["player / Appearance / Y"] = { "pinno", 255000, "" },
    ["player / Layout / Buff size"] = { "pinno", 172000, "" },
    ["player / Layout / Buff spacing"] = { "pinno", 172000, "" },
    ["player / Layout / Buffs X"] = { "pinno", 168000, "" },
    ["player / Layout / Buffs Y"] = { "pinno", 168000, "" },
    ["player / Layout / Debuff size"] = { "pinno", 171000, "" },
    -- Raised 171000 to 272000 in p3-settings-scale (D13): the fourth value the wider slider
    -- reaches measures 224200 (226400 with a druid in cat form); the first three 156100.
    ["player / Layout / Debuff spacing"] = { "pinno", 279100, "" }, -- measured 273300 with the bigger buffs and tooltip tag, plus 2 percent
    ["player / Layout / Debuffs X"] = { "pinno", 168000, "" },
    ["player / Layout / Debuffs Y"] = { "pinno", 168000, "" },
    ["player / Layout / Icon size"] = { "pinno", 211000, "" },
    ["player / Layout / Left group X"] = { "pinno", 211000, "" },
    ["player / Layout / Left group Y"] = { "pinno", 211000, "" },
    ["player / Layout / Right group X"] = { "pinno", 211000, "" },
    ["player / Layout / Right group Y"] = { "pinno", 211000, "" },
}
local RAIL_OFF_PASS = { rows = RAIL_OFF_SLIDERS, setup = function(ns)
    assert(ns.Player.Set("rail.on", false), "the rail off")
    stub.RunTimers()
end }

-- The selected text's sliders under the rail: the rail replaces the name the page selects first
-- (Option A), so these sweep with the amount selected. Moving the amount across lays the rail's
-- name box out again on each frame.
local RAIL_TEXT_SLIDERS = {

    -- Size measures 13100 with Render.Execute's split between a pooled and a new texture
    -- (p3-window-reach review 3) and Global appearance's link stage (p3-settings-global) together,
    -- as with either alone; its budget was 13000 before both. Measured plus about a fifth.
    ["player / Appearance / Size"] = { "pinno", 15500, "" },
    ["player / Appearance / Text opacity"] = { "pinno", 13000, "" },
    ["player / Appearance / X"] = { "pinno", 559000, "" },
    ["player / Appearance / Y"] = { "pinno", 303000, "" },
}
local RAIL_TEXT_PASS = { rows = RAIL_TEXT_SLIDERS, setup = selectAmount }

local function registerRailOff()
    T.test("lag drag: the player's Layout and Appearance sliders the rail touches, with the rail off, held still and"
        .. " dragged, stay inside their budgets from before the rail", function()
        local records = sweepModule("player", { [2] = true, [4] = true }, RAIL_OFF_PASS)
        T.eq(#records, 19, "all 19 swept")
    end)
    T.test("lag drag: the selected text's sliders on the player's Appearance tab, the amount selected under the rail,"
        .. " held still and dragged, write once per change in budget", function()
        local records = sweepModule("player", { [4] = true }, RAIL_TEXT_PASS)
        T.eq(#records, 4, "all 4 swept")
    end)
end

local function registerPorcelain()
    T.test("lag drag: the Porcelain power stops' sliders on the player's Appearance tab, under the stops look, held"
        .. " still and dragged, write once per change in budget", function()
        sweepModule("player", { [4] = true }, PORCELAIN_PASS)
    end)
end

-- The plates' threat fill opacity, shown only while the set's Threat look fills the face (Off by
-- default, docs/tasks/p2-plates.yaml "group look"): a pass of its own with the look on Fill only,
-- in file k for file f's CPU budget.
local PLATES_FILL_PASS = { rows = { ["plates / Body / Threat fill opacity (%)"] = { "pinno", 19500, "" } },
    setup = function(ns)
        ns.mod.db.plates.other = { threatLook = "fill" }
        stub.RunTimers()
    end }

-- Global appearance's unit frame sliders on a second gesture: each global already stored off its
-- default, so the reset mark shows through the whole drag (file q). An unchanged mark is not
-- painted again on a held frame, so the first gesture's budgets hold.
local GLOBAL_SET_ROWS = {}
for _, name in ipairs({ "Bloom opacity", "Health border opacity", "Health border thickness (px)", "Health shadow opacity",
    "Power opacity" }) do
    local row = "general / Unit frames / " .. name
    GLOBAL_SET_ROWS[row] = SLIDERS[row]
end
local GLOBAL_SET_PASS = { rows = GLOBAL_SET_ROWS, setup = function(ns)
    for g, v in pairs({ ["unit.bloom"] = 0.3, ["unit.healthBorderOpacity"] = 0.5, ["unit.healthBorderWidth"] = 2,
        ["unit.healthShadowAlpha"] = 0.4, ["unit.powerOpacity"] = 0.6 }) do
        assert(ns.Links.SetGlobal(g, v), g)
    end
    ns.Workspace.GeneralChanged()
end }

-- The player's Layout and Appearance sliders and the rail-off pass with a druid in cat form from
-- login (review 2 of p3-settings-global): every global stored at its default and Power marked to
-- follow Global appearance, so the nested druid mana draws under the strip and follows the global
-- opacity. Layout and the rail-off pass run in file r, Appearance in files s and ax. Every other row keeps
-- its mage budget. The rows below measure over theirs in cat form (2026-12-18); each cat-form
-- budget is its measure plus about a fifth.
--   * The gap and the rail-off X and Y: Codex measured them over on 9d995aa, before S1, so the
--     nested mana's cost predates S1 (review 2: 392800, 256500, 256100 at fae9110).
--   * Hit flash thickness, Power angle size and Power rim thickness: over in this world before
--     review 2's changes too (395600, 700100, 569900); not measured before S1.
--   * Bloom and Shadow softness: under before review 2's changes (468300, 468700), over by under
--     1% since its secret test on every material read (Style.MaterialRead).
--   * Health fill opacity: 345000 after other sliders, 354200 as the first of file s's half.
local DRUID_CAT_FILES = { r = true, s = true, ax = true }
local DRUID_CAT_BUDGET = {
    ["player / Appearance / Rail background opacity"] = 421000, -- 350700
    ["player / Layout / Health to power gap"] = 475000, -- 395900
    ["player / Appearance / X"] = 310000, -- 257900
    ["player / Appearance / Y"] = 310000, -- 257500
    ["player / Appearance / Health fill opacity"] = 426000, -- 354200
    ["player / Appearance / Hit flash thickness (px)"] = 478000, -- 398000
    ["player / Appearance / Power angle size (px)"] = 843000, -- 702600
    ["player / Appearance / Power rim thickness (px)"] = 686000, -- 571300
    ["player / Appearance / Bloom softness (px)"] = 568000, -- 472900
    ["player / Appearance / Shadow softness (px)"] = 566000, -- 471400
}
local function druidCatRows(from, prefix)
    local out = {}
    for name, row in pairs(from) do
        if name:find(prefix, 1, true) == 1 then
            out[name] = { row[1], DRUID_CAT_BUDGET[name] or row[2], row[3] }
        end
    end
    return out
end
local function druidCatSetup(ns, railOff)
    local L, P = ns.Links, ns.Player
    for name, def in pairs(L.GLOBAL) do assert(L.SetGlobal(name, def.default), name) end
    local _, ok = L.FollowSection("player", P.Settings(), "power", function(k) return P.Reset(k) end)
    assert(ok, "Power follows Global appearance")
    if railOff then assert(P.Set("rail.on", false), "the rail off") end
    ns.Workspace.GeneralChanged()
    stub.RunTimers()
    assert(P.ShowsMana(), "the nested druid mana shows in cat form")
end

local function registerDruidCat(file)
    if file == "r" then
        T.test("lag drag: the player's Layout sliders with a druid in cat form and Power following Global appearance,"
            .. " held still and dragged, write once per change in budget", function()
            sweepModule("player", { [2] = true }, { rows = druidCatRows(SLIDERS, "player / Layout / "),
                setup = function(ns) druidCatSetup(ns) end })
        end)
        T.test("lag drag: the rail-off pass with a druid in cat form and Power following Global appearance, held still"
            .. " and dragged, stays in budget", function()
            local rows = druidCatRows(RAIL_OFF_SLIDERS, "player / ")
            local records = sweepModule("player", { [2] = true, [4] = true }, { rows = rows,
                setup = function(ns) druidCatSetup(ns, true) end })
            T.eq(#records, 19, "all 19 swept")
        end)
    else
        local part = file == "s" and { 1, 2 } or { 2, 2 }
        T.test("lag drag: the player's Appearance sliders with a druid in cat form and Power following Global"
            .. " appearance, held still and dragged, write once per change in budget (part " .. part[1] .. " of 2)", function()
            sweepModule("player", { [4] = true }, { rows = druidCatRows(SLIDERS, "player / Appearance / "),
                setup = function(ns) druidCatSetup(ns) end }, part)
        end)
    end
end

local function registerGlobalSet()
    T.test("lag drag: Global appearance's unit frame sliders, each global already set so its reset mark shows, held"
        .. " still and dragged, stay inside their first gesture's budgets", function()
        local records = sweepModule("general", { [2] = true }, GLOBAL_SET_PASS)
        T.eq(#records, 5, "all 5 swept")
    end)
end

local function registerPlatesFill()
    T.test("lag drag: the plates' threat fill opacity, under Threat look Fill only, held still and dragged, writes"
        .. " once per change in budget", function()
        local records = sweepModule("plates", { [2] = true }, PLATES_FILL_PASS)
        T.eq(#records, 1, "swept")
    end)
end

-- The power strip's own pieces' pass, in file e beside the threat page for file f's CPU budget.
local function registerPieces()
    T.test("lag drag: the power strip's own pieces' sliders on the player's Appearance tab, under look D with the"
        .. " bridge on, held still and dragged, write once per change in budget", function()
        sweepModule("player", { [4] = true }, PIECE_PASS)
    end)
end

-- The two-lane look's own swing sliders, off in place under the joined housing: passes of their
-- own with the swing timer on the two lanes (docs/tasks/p1-swing.yaml), on the Swing timer tab.
-- The tracer and head draw attached, the signature on its own, so each has its pass.
local SWING_LANES_SLIDERS = {
    ["player / Swing timer / Gap between hands"] = { "pinno", 14000, "" },
    ["player / Swing timer / Border opacity"] = { "pinno", 14000, "" },
    ["player / Swing timer / Brightness %"] = { "pinno", 14000, "" },
    ["player / Swing timer / Fill opacity"] = { "pinno", 14000, "" },
    ["player / Swing timer / Head opacity"] = { "pinno", 15000, "" },
    ["player / Swing timer / Motion strength"] = { "pinno", 15000, "" },
    ["player / Swing timer / Saturation %"] = { "pinno", 14000, "" },
    ["player / Swing timer / Tracer opacity"] = { "pinno", 15000, "" },
    ["player / Swing timer / Track opacity"] = { "pinno", 14000, "" },
}
local SWING_LANES_PASS = { rows = SWING_LANES_SLIDERS, setup = function(ns)
    assert(ns.Player.Set("swing.look", "lanes"), "the two-lane look")
    stub.RunTimers()
end }
local SWING_SIGNATURE_SLIDERS = {
    ["player / Swing timer / Signature opacity"] = { "pinno", 15000, "" },
    ["player / Swing timer / Signature reach %"] = { "pinno", 15000, "" },
}
local SWING_SIGNATURE_PASS = { rows = SWING_SIGNATURE_SLIDERS, setup = function(ns)
    assert(ns.Player.Set("swing.look", "lanes"), "the two-lane look")
    assert(ns.Player.Set("swing.attach", false), "on its own")
    stub.RunTimers()
end }

local function registerSwingLanes()
    T.test("lag drag: the two-lane swing look's sliders on the player's Swing timer tab, under that look, held still"
        .. " and dragged, write once per change in budget", function()
        sweepModule("player", { [7] = true }, SWING_LANES_PASS)
    end)
    T.test("lag drag: the two-lane swing look's signature sliders on the player's Swing timer tab, on its own, held"
        .. " still and dragged, write once per change in budget", function()
        sweepModule("player", { [7] = true }, SWING_SIGNATURE_PASS)
    end)
end

-- The pages with no slider.
local NO_SLIDER = { profiles = true, questjournal = true, bags = true, auction = true, life = true }

-- Every slider that takes input, hidden mid-drag by a tab change (when the page has two tabs)
-- and by closing Settings.
local function registerHidden(entries)
    for _, e in ipairs(entries) do
        local module, only = e[1], e[2]
        local part = e[4]
        local suffix = part and (" (part " .. part[1] .. " of " .. part[2] .. ")") or ""
        T.test("lag drag: every slider on the " .. module .. " pages" .. e[3] .. ", hidden mid-drag by a tab change or by"
            .. " closing Settings, does not keep dragging" .. suffix, function()
            local ns, _, n = world(module)
            local problems, tried, found, kept = {}, {}, {}, 0
            interpreted(function()
                local list, tabs = slidersOf(ns, module, only)
                for i, s in ipairs(list) do
                    if (not part or (i - part[1]) % part[2] == 0) and takesInput(ns, module, s) then
                        tried[#tried + 1] = s.name
                        local ways = {}
                        local function try(way, away)
                            local wrong, restored = hiddenMidDrag(ns, n, module, s, away)
                            if wrong then ways[#ways + 1] = way .. ": " .. wrong end
                            for _, p in ipairs(restored) do problems[#problems + 1] = s.name .. " (" .. way .. "): " .. p end
                        end
                        if tabs >= 2 then
                            local other = s.tab == 1 and 2 or 1
                            try("tab change", function() openTab(ns, module, other) end)
                        end
                        try("Settings closed", function() ns.Workspace.Close() end)
                        if #ways > 0 then
                            found[s.name] = table.concat(ways, "; ")
                            kept = kept + 1
                        end
                    end
                end
            end)
            ns.Workspace.Close()
            departures("hidden", module, tried, found, "dragging once back", problems)
            print(("  drag %s hidden mid-drag: %d sliders tried, %d keep dragging"):format(module, #tried, kept))
            T.truthy(module == "general" or NO_SLIDER[module] or #tried > 0, module .. ": a slider that takes input")
            T.eq(table.concat(problems, "\n  "), "", module .. ": a slider hidden mid-drag")
        end)
    end
end

-- == The grip ==

local function gripCase(module)
    local ns, _, n = world(module)
    ns.Workspace.Open(module)
    local win = ns.Workspace.Window()
    local f, grip, G = win.p.frame, win.grip, ns.Geometry
    -- The window's saved settings, read each time: an open saves no size, so the store may
    -- not exist until the release.
    local function stored() return (ns.mod.db.instances or {}).workspace or {} end

    -- The client: a StartSizing sizes the frame to the pointer each frame until it stops.
    local client = {}
    f.StartSizing = function()
        local x, y = GetCursorPosition()
        client.hold = { frame = f, x = x, y = y, w = f:GetWidth(), h = f:GetHeight() }
    end
    local stopSizing = f.StopMovingOrSizing
    f.StopMovingOrSizing = function(...)
        client.hold = nil
        return stopSizing(...)
    end
    local holding, hides = false, 0
    local hide = grip.Hide
    grip.Hide = function(self, ...)
        if holding and self:IsShown() then hides = hides + 1 end
        return hide(self, ...)
    end

    local problems, worst, grids, hidden = {}, 0, 0, 0
    local function bad(text) problems[#problems + 1] = text end
    local unit = G.Px(f, 1) * f:GetEffectiveScale()
    local w0, h0 = ns.Workspace.DEFAULTS.w, ns.Workspace.DEFAULTS.h
    local drawn
    interpreted(function()
        stub.cursorPos = { 500, 500 }
        button(true)
        zero(n)
        holding = true
        grip:GetScript("OnMouseDown")(grip, "LeftButton")
        for _ = 1, 30 do step(client) end
        if num(n, "full") + num(n, "grid") > 0 then
            bad(("a still pointer laid Settings out: %d full layouts, %d page reflows"):format(num(n, "full"), num(n, "grid")))
        end
        zero(n)
        for i = 1, 60 do
            stub.cursorPos = { 500 + i * unit, 500 - i * unit }
            local ticks = step(client)
            if ticks > worst then worst = ticks end
            if not grip:IsShown() then hidden = hidden + 1 end
        end
        grids = num(n, "grid")
        if num(n, "full") > 0 then
            bad(("per-frame full layout: Settings laid out in full %d times over 60 frames while held"):format(num(n, "full")))
        end
        if hides > 0 or hidden > 0 then
            bad(("the grip hid %d times while held (hidden at %d frame ends): a hidden grip never hears the release,"
                .. " the drag sticks"):format(hides, hidden))
        end
        if grids > 60 then bad(("%d page reflows over 60 frames"):format(grids)) end
        local st = stored()
        if st.w ~= nil or st.h ~= nil then bad(("stored %sx%s while held"):format(tostring(st.w), tostring(st.h))) end
        if win.p.w == nil or win.p.w <= w0 then bad("the window did not follow the drag (live layout)") end
        drawn = { w = win.p.w, h = win.p.h }

        -- Release, then the pointer moves on with the button up: nothing follows it.
        holding = false
        button(false)
        if grip:IsVisible() then
            grip:GetScript("OnMouseUp")(grip, "LeftButton")
        else
            bad("the grip is hidden at release: it never hears the mouse up, the drag sticks")
        end
        stub.cursorPos = { 700, 300 }
        for _ = 1, 10 do step(client) end
    end)
    local s = ns.Layout.Scale(f)
    budgetCheck(module .. " grip", worst, GRIP_BUDGET[module] or 0, problems)
    T.eq(table.concat(problems, "\n  "), "", module .. ": the Settings grip held and dragged")
    T.eq(win.p.w .. "x" .. win.p.h, drawn.w .. "x" .. drawn.h, module .. ": the size stays put once released")
    local st = stored()
    T.eq(tostring(st.w) .. "x" .. tostring(st.h), math.floor(drawn.w / s + 0.5) .. "x" .. math.floor(drawn.h / s + 0.5),
        module .. ": the size drawn at release is the size stored")
    print(("  drag grip %s: %d page reflows over 60 frames, worst frame %d of %d"):format(module, grids, worst,
        GRIP_BUDGET[module] or 0))
    ns.Workspace.Close()
end

-- The grip taken while the spine's marker glides: the page's group closed, then the grip held
-- 0 to 15 frames later and dragged. Every frame from the hold on stays in the page's grip budget
-- (p3-settings-spine review 1, finding 9: 600900 of 600000 on Totems when both ran).
local GLIDE_DELAYS = { 0, 2, 5, 10, 15 }
local function gripGlideCase(module)
    local ns = world(module)
    ns.Workspace.Open(module)
    local win = ns.Workspace.Window()
    local f, grip, G, S = win.p.frame, win.grip, ns.Geometry, ns.WorkspaceSpine
    local unit = G.Px(f, 1) * f:GetEffectiveScale()
    local worst, glides = 0, 0
    interpreted(function()
        for _, delay in ipairs(GLIDE_DELAYS) do
            S.Click(win.spine, "head", S.GroupId(module))
            if win.spine.motion then glides = glides + 1 end
            for _ = 1, delay do step() end
            stub.cursorPos = { 500, 500 }
            button(true)
            grip:GetScript("OnMouseDown")(grip, "LeftButton")
            for i = 1, 20 do
                stub.cursorPos = { 500 + i * unit, 500 - i * unit }
                worst = math.max(worst, step())
            end
            button(false)
            grip:GetScript("OnMouseUp")(grip, "LeftButton")
            for _ = 1, 25 do step() end
        end
    end)
    T.eq(glides, #GLIDE_DELAYS, module .. ": each group change started a glide")
    T.truthy(worst <= (GRIP_BUDGET[module] or 0), ("%s: %d Lua instructions in the worst held frame after a glide,"
        .. " budget %d"):format(module, worst, GRIP_BUDGET[module] or 0))
    print(("  drag grip %s mid-glide: worst frame %d of %d"):format(module, worst, GRIP_BUDGET[module] or 0))
    ns.Workspace.Close()
end

-- The grip on each page, since each page lays out its own controls live. Totems, the page
-- closest to its budget, also takes the grip mid-glide.
local function registerGrips(pages)
    for _, module in ipairs(pages) do
        T.test("lag drag: the Settings grip on the " .. module .. " pages, held and dragged, lays out live in budget,"
            .. " stays shown and stores the size once", function()
            gripCase(module)
        end)
        if module == "totems" then
            T.test("lag drag: the Settings grip on the totems pages taken mid-glide stays in budget", function()
                gripGlideCase(module)
            end)
        end
    end
end

-- The pages each drag test file runs. Every page in PAGES belongs to exactly one file;
-- tests/test_tours.lua checks it. File d runs the player's Porcelain power pass
-- (registerPorcelain), file e the power strip's pieces' pass (registerPieces), file f the
-- meter's 009 looks pass (NINE_PASS), file g the rail-off pass (registerRailOff) and the threat
-- window's old look pass (THREAT_NINE_PASS), file q Global appearance's second-gesture pass
-- (registerGlobalSet), files r, s and ax the druid cat-form passes (registerDruidCat; s and ax
-- each half of the Appearance tab).
local FILES = {
    a = { "meters" },
    ba = { "general" },
    b = { "chat", "player" },
    c = { "raid" },
    d = {},
    e = { "threat" },
    f = { "plates" },
    g = {},
    h = { "target" },
    i = {},
    j = { "windows" },
    k = {},
    l = {},
    m = { "party" },
    n = { "targettarget", "minimap" },
    o = { "focus" },
    p = { "pet", "buffs", "portraits" },
    q = { "totems", "profiles", "actionbars" },
    r = { "tooltips" },
    s = {},
    v = {},
    w = {},
    x = {},
    y = {},
    z = {},
    aa = {},
    ab = {},
    ac = {},
    ad = {},
    ae = {},
    ah = {},
    ai = {},
    ak = {},
    al = {},
    ao = {},
    ap = {},
    aq = {},
    ar = {},
    as = {},
    at = {},
    au = { "xp" },
    av = {},
    aw = {},
    ax = {},
    ay = {},
    az = { "banners", "flight", "afk", "healermana" },
    bb = { "databar", "datatexts", "loot" },
    bf = { "druidbars" },
    bj = { "arena" },
    bk = {},
    bl = {},
    bm = { "focustarget" },
    bn = {},
    bo = {},
    bg = {},
    bh = {},
    bi = {},
    bd = {},
    be = {},
    bp = { "allunits", "personal", "combattext" },
    bq = { "cooldowns", "procs" },
    br = {},
    bt = RETAIL and { "boss" } or {},
    bu = {},
    bv = {},
    bw = {},
    bx = {},
    by = {},
    bs = { "questtracker", "questjournal", "character", "bags", "npc", "auction", "life" },
}

-- A page too large for one file's CPU budget sweeps some of its tabs in another file: page ->
-- { file = { tab numbers } }. The file that holds the page in FILES sweeps its other tabs and its
-- grip, so every tab is swept once. The player page's Cast bar tab (with the Ivory Pulse rows,
-- docs/tasks/p1-cast.yaml) runs in file y, its Appearance tab (with the V2 material's rows,
-- docs/tasks/player-v2-health.yaml) in file d and its Swing timer tab in file l.
-- The chat page's Appearance tab, with the rail window's rows, runs in file e. The Target's page
-- (docs/tasks/p1-target.yaml) runs in file h, its Appearance tab in file i (its hidden-mid-drag
-- cases in file k) and its Cast bar tab in file j. Raid runs in file c, its Auras and Dispel tabs
-- (R2) in file v. Party runs in file m,
-- with its 32 Cast sliders in file br and its Auras tab (with the icon
-- look's rows, docs/tasks/p2-group-auras.yaml) in file at. The focus runs in file o, its
-- Cast bar tab in file z. The Windows page runs in file j. Global appearance's Cast bars tab runs in file bd, its Panels tab in file be, Daylight UI's own tabs in file br.
-- The Icons tabs run in file bg (Party, Focus) and file bh (Raid, Target). The Target's Threat and damage tab runs in file bi.
local TAB_SPLIT = { player = { y = { 6 }, d = { 4 }, l = { 7 } }, chat = { e = { 3 } },
    target = { i = { 4 }, j = { 6 }, bh = { 8 }, bi = { 9 } }, party = { br = { 7 }, at = { 9 }, bg = { 11 } }, raid = { v = { 8, 9 }, bh = { 10 } },
    focus = { z = { 8 }, bg = { 9 } },
    general = { bd = { 3 }, be = { 4 }, br = { 5, 6, 7, 8, 9 } } }

-- A tab too large for one file's CPU budget is swept in parts, slider by slider, as
-- HIDDEN_MOVED's cases are: page -> { from, to }, from the file TAB_SPLIT or FILES gives the tab,
-- to naming each file with its part { k, n }. from is one of them. The Target's Appearance tab
-- is swept by files i and ak, the player's by files d and al, the target of target's page by n and ar, the
-- PvP frames' by bj and bk (its hidden cases in bl), the focus target's by bm and bn (its hidden cases in bo), the boss frames', on
-- retail alone, by bt, bu, bv and by (its hidden cases in bw and bx).
local SWEEP_PARTED = {
    target = { from = "i", to = { i = { 1, 2 }, ak = { 2, 2 } } },
    player = { from = "d", to = { d = { 1, 2 }, al = { 2, 2 } } },
    targettarget = { from = "n", to = { n = { 1, 2 }, ar = { 2, 2 } } },
    focustarget = { from = "bm", to = { bm = { 1, 2 }, bn = { 2, 2 } } },
    arena = { from = "bj", to = { bj = { 1, 2 }, bk = { 2, 2 } } },
    boss = { from = "bt", to = { bt = { 1, 4 }, bu = { 2, 4 }, bv = { 3, 4 }, by = { 4, 4 } } },
}

-- The files that sweep CLASSIC_SLIDERS, the two-lane swing look's pass and TONAL_CHAT_SLIDERS, the
-- file that hides TONAL_CHAT_SLIDERS mid-drag, and the files of the meter's 009-look pass and the
-- Porcelain power stops' pass.
local CLASSIC_FILE, SWING_LANES_FILE = "au", "l"
local TONAL_CHAT_FILE, TONAL_CHAT_HIDDEN_FILE = "g", "g"
local NINE_FILE, PORCELAIN_FILE = "f", "d"
-- A page's split tabs whose hidden-mid-drag cases run in other files than their sweep: page ->
-- { from, to }, to naming each file with its part { k, n }: it runs every n-th slider from the k-th.
-- The player's Appearance tab (file d) has them in files q and x, for file f's CPU budget (f took 57
-- CPU s alone and 68 under the full suite with them; 18 without). The Target's Appearance tab has them
-- in files k, w, ah and ai.
-- A page lists one move for each file whose hidden cases go. owner: the from file holds the page
-- in FILES, so it moves the cases of the tabs it sweeps there. The Target's other hidden cases
-- move for file h's and file j's CPU budgets (file aa and ab, and ac), the pet's for file p's
-- (ad) and the target-of-target's for file n's (ae). The Target's Appearance tab cases split in four.
-- Also moved for a CPU budget: the player's Cast bar tab (file y to ap), the focus's (z to ao, o to ay), the
-- Windows page (j to aq), the party's (m to as) and the raid's (c to av, v to aw).
local HIDDEN_MOVED = {
    player = { { from = "d", to = { q = { 1, 2 }, x = { 2, 2 } } }, { from = "y", to = { ap = { 1, 1 } } } },
    focus = { { from = "z", to = { ao = { 1, 1 } } }, { from = "o", owner = true, to = { ay = { 1, 1 } } } },
    windows = { { from = "j", owner = true, to = { aq = { 1, 1 } } } },
    party = { { from = "m", owner = true, to = { as = { 1, 1 } } } },
    target = { { from = "i", to = { k = { 1, 4 }, w = { 2, 4 }, ah = { 3, 4 }, ai = { 4, 4 } } },
        { from = "h", owner = true, to = { aa = { 1, 2 }, ab = { 2, 2 } } },
        { from = "j", to = { ac = { 1, 1 } } } },
    pet = { { from = "p", owner = true, to = { ad = { 1, 1 } } } },
    focustarget = { { from = "bm", owner = true, to = { bo = { 1, 1 } } } },
    arena = { { from = "bj", owner = true, to = { bl = { 1, 1 } } } },
    boss = { { from = "bt", owner = true, to = { bw = { 1, 2 }, bx = { 2, 2 } } } },
    raid = { { from = "c", owner = true, to = { av = { 1, 1 } } }, { from = "v", to = { aw = { 1, 1 } } } },
    targettarget = { { from = "n", owner = true, to = { ae = { 1, 1 } } } },
}


-- The tab set a file sweeps of page: owner, the file holding the page; nil means every tab.
local function tabsFor(page, file, owner)
    local split = TAB_SPLIT[page]
    if not split then return nil, "" end
    local set, list = {}, {}
    if owner then
        local away = {}
        for f, tabs in pairs(split) do
            if f ~= file then for _, t in ipairs(tabs) do away[t] = true end end
        end
        for t = 1, 32 do if not away[t] then set[t] = true end end
        return set, " (tabs not split off)"
    end
    for _, t in ipairs(split[file] or {}) do
        set[t] = true
        list[#list + 1] = tostring(t)
    end
    return set, " (tabs " .. table.concat(list, ", ") .. ")"
end

-- Registers the sweep, the hidden-mid-drag cases and the grip for pages, and the tabs of other
-- files' pages TAB_SPLIT gives this file.
local function register(pages)
    local known = {}
    for _, page in ipairs(PAGES) do known[page] = true end
    for _, page in ipairs(pages) do
        assert(known[page], "lag drag: unknown page " .. tostring(page))
    end
    local file
    for name, list in pairs(FILES) do
        if list == pages then file = name end
    end
    local entries, mine = {}, {}
    for _, page in ipairs(pages) do
        mine[page] = true
        local only, what = tabsFor(page, file, true)
        entries[#entries + 1] = { page, only, what }
    end
    for page, split in pairs(TAB_SPLIT) do
        if not mine[page] and split[file] then
            local only, what = tabsFor(page, file, false)
            entries[#entries + 1] = { page, only, what }
        end
    end
    local hidden = {}
    for _, e in ipairs(entries) do
        local away = false
        for _, moved in ipairs(HIDDEN_MOVED[e[1]] or {}) do
            if moved.from == file and (moved.owner or not mine[e[1]]) then away = true end
        end
        if not away then hidden[#hidden + 1] = e end
    end
    for page, list in pairs(HIDDEN_MOVED) do
        for _, moved in ipairs(list) do
            if moved.to[file] then
                local only, what = tabsFor(page, moved.from, moved.owner == true)
                hidden[#hidden + 1] = { page, only, what, moved.to[file] }
            end
        end
    end
    -- A parted tab's other files sweep their part and take none of its hidden cases.
    for page, parted in pairs(SWEEP_PARTED) do
        local part = parted.to[file]
        if part and parted.from == file then
            for _, e in ipairs(entries) do if e[1] == page then e.part = part end end
        elseif part then
            local only, what = tabsFor(page, parted.from, false)
            entries[#entries + 1] = { page, only, what, part = part }
        end
    end
    for _, e in ipairs(entries) do if e[1] == "target" then targetOn = true end end
    for _, e in ipairs(hidden) do if e[1] == "target" then targetOn = true end end
    for _, e in ipairs(entries) do if e[1] == "targettarget" then totOn = true end end
    for _, e in ipairs(hidden) do if e[1] == "targettarget" then totOn = true end end
    for _, e in ipairs(entries) do if e[1] == "focus" then focusOn = true end end
    for _, e in ipairs(hidden) do if e[1] == "focus" then focusOn = true end end
    for _, e in ipairs(entries) do if e[1] == "focustarget" then focusTargetOn = true end end
    for _, e in ipairs(hidden) do if e[1] == "focustarget" then focusTargetOn = true end end
    for _, e in ipairs(entries) do if e[1] == "pet" then petOn = true end end
    for _, e in ipairs(hidden) do if e[1] == "pet" then petOn = true end end
    for _, e in ipairs(entries) do if e[1] == "arena" then arenaOn = true end end
    for _, e in ipairs(hidden) do if e[1] == "arena" then arenaOn = true end end
    for _, e in ipairs(entries) do if e[1] == "boss" then bossOn = true end end
    for _, e in ipairs(entries) do if e[1] == "windows" then windowsOn = true end end
    print("  lag drag pages: " .. table.concat(pages, ", "))
    registerSweeps(entries)
    registerHidden(hidden)
    registerGrips(pages)
    if file == CLASSIC_FILE then
        T.test("lag drag: the xp sliders that need the classic look, held still and dragged on it, write once per"
            .. " change in budget", classicSweep)
        T.test("lag drag: the xp sliders the comic look leaves off, held still and dragged on the look before it, write once per"
            .. " change in budget", currentSweep)
    end
    if file == "bb" then
        T.test("lag drag: the databar sliders the comic looks leave off, held still and dragged on Daylight UI's look, write once per"
            .. " change in budget", databarSweep)
    end
    if file == SWING_LANES_FILE then registerSwingLanes() end
    if file == TONAL_CHAT_FILE then
        T.test("lag drag: the chat sliders that need the header band look, held still and dragged on it, write once"
            .. " per change in budget", tonalChatSweep)
    end
    if file == TONAL_CHAT_HIDDEN_FILE then
        T.test("lag drag: the chat sliders that need the header band look, hidden mid-drag on it by a tab change or by"
            .. " closing Settings, do not keep dragging", tonalChatHidden)
    end
    if file == PORCELAIN_FILE then registerPorcelain() end
    if file == "g" then
        registerRailOff()
        T.test("lag drag: the threat window's sliders from before Study 038, on its old look, held still and dragged,"
            .. " write once per change in their earlier budgets", function()
            sweepModule("threat", nil, THREAT_NINE_PASS)
        end)
    end
    if file == NINE_FILE then
        T.test("lag drag: the meter's sliders from before Study 038, on the 009 looks, held still and dragged, write"
            .. " once per change in their earlier budgets", function()
            sweepModule("meters", nil, NINE_PASS)
        end)
    end
    if file == "e" then registerPieces() end
    if file == "k" then registerPlatesFill() end
    if file == "q" then registerGlobalSet() end
    if DRUID_CAT_FILES[file] then
        druidCat = true
        registerDruidCat(file)
    end
end

-- The same for a page only retail has. Forever's own check is that it has none.
local function registerRetail(pages)
    if RETAIL then return register(pages) end
    T.test("lag drag: Forever has no boss frames' page to sweep", function()
        local ns = world("player")
        T.isnil(ns.Player.Boss)
    end)
end

-- == One slider from many starts, on many screens ==

-- Sliders whose drag cost depends on where the gesture starts and on the screen (a border's
-- strips change at thickness steps, and the step falls elsewhere at each pixel scale): each is
-- dragged from each of starts on each of SCREENS, at each of angles (the same page's angle size,
-- 0 for square), on a fresh world each time, and its worst held frame across them all stays
-- inside its SLIDERS budget. A start is a value set first, or "untouched": the setting left as it
-- loads (inherited), pressed where it stands, so the first changing frame is the player's first
-- change, reset mark and all. budgets: the worst held frame across them all, by angle. Each
-- angle runs in a file of its own (test_lag_drag_t square, test_lag_drag_u angled).
--
-- The pet's border thickness (p3-window-reach review 3, finding 5). Square, the untouched first
-- change measured 176900 at 1920x1080 (295800 before Render.Execute set a new texture's state
-- once and placed it with one pixel read), warmed starts at most 131000. With a 1 px angle the
-- border is laid by the ring scan at each thickness step: up to 389700 from a set start and
-- 391600 untouched, both at 2560x1440. Budgets 195000 square and 430000 angled, each the worst
-- plus a tenth; the file p sweep keeps the slider's SLIDERS budget.
local SCREENS = { { 1920, 1080, 1 }, { 2560, 1440, 1 }, { 2560, 1440, 768 / 1440 }, { 1366, 768, 1 },
    { 3840, 2160, 768 / 2160 } }

local SPREAD = {
    ["pet / Health / Border thickness (px)"] = { starts = { "untouched", 0, 1, 2, 3, 4, 5, 6 },
        angle = "pet / Health / Angle size (px)", budgets = { [0] = 195000, [1] = 430000 } },
}

local function spreadOne(module, name, spec, angles, screens)
    local worst, at, problems = 0, nil, {}
    for _, index in ipairs(screens) do
        local screen = SCREENS[index]
        for _, angle in ipairs(angles) do
            for _, v in ipairs(spec.starts) do
                local ns, _, n = world(module)
                stub.SetScreen(screen[1], screen[2], screen[3])
                stub.FireEvent("UI_SCALE_CHANGED")
                stub.FireEvent("DISPLAY_SIZE_CHANGED")
                stub.RunTimers()
                interpreted(function()
                    local found, cut
                    for _, sl in ipairs((slidersOf(ns, module))) do
                        if sl.name == name then found = sl end
                        if sl.name == spec.angle then cut = sl end
                    end
                    assert(found, "lag drag spread: no slider " .. name)
                    assert(cut, "lag drag spread: no slider " .. spec.angle)
                    if angle > 0 then
                        control(ns, module, cut).o.set(angle)
                        stub.RunTimers()
                    end
                    local o = control(ns, module, found).o
                    local from = v == "untouched" and o.get() or v
                    if from >= o.min and from <= o.max then
                        if v ~= "untouched" then
                            o.set(v)
                            stub.RunTimers()
                        end
                        found.at = (from - o.min) / (o.max - o.min) * 0.999
                        if found.at + travel(o) > 1 then found.at = 1 - travel(o) end
                        local r = sweep(ns, n, module, found)
                        for _, p in ipairs(r.problems) do problems[#problems + 1] = p end
                        local where = ("from %s, angle %s, at %dx%d scale %.3f"):format(tostring(v), angle, screen[1],
                            screen[2], screen[3])
                        print(("    %s %s: worst frame %d"):format(name, where, r.worst))
                        if r.worst > worst then worst, at = r.worst, where end
                    end
                end)
                ns.Workspace.Close()
            end
        end
    end
    return worst, at, problems
end

-- Registers the SPREAD rows of pages, in a file of their own (each start loads a fresh world).
-- angle: the one angle this file sweeps. screens: the indexes of SCREENS it runs, all five by default.
local function registerSpread(pages, angle, screens)
    screens = screens or { 1, 2, 3, 4, 5 }
    local mine = {}
    for _, page in ipairs(pages) do mine[page] = true end
    petOn, targetOn = mine.pet == true, mine.target == true
    focusOn, totOn = mine.focus == true, mine.targettarget == true
    for name, spec in pairs(SPREAD) do
        local module = name:match("^(%S+) / ")
        if mine[module] then
            local shape = angle > 0 and ("angled " .. angle .. " px") or "square"
            local part = #screens < 5 and (" (screens " .. table.concat(screens, ", ") .. ")") or ""
            T.test("lag drag: " .. name .. ", " .. shape .. ", dragged from every start, untouched too, on five screens"
                .. " stays in budget" .. part, function()
                local worst, at, problems = spreadOne(module, name, spec, { angle }, screens)
                local budget = spec.budgets[angle]
                print(("  %s: worst held frame %d (%s), budget %d"):format(name, worst, tostring(at), budget))
                budgetCheck(name, worst, budget, problems)
                T.eq(table.concat(problems, "\n  "), "", name)
            end)
        end
    end
end

-- == Live while held (D15) ==
--
-- Every setting applies live while it changes (D15, owner 2026-12-20): a held slider draws the
-- live frames and the Settings Preview at each value it passes, and a value typed in its number
-- box draws at each keystroke that parses. The check follows every widget the gesture touched:
-- what a widget looks like while held must be what it looks like once the gesture ends, so the
-- release (or Enter) changes nothing the player can see. Widgets that change on their own over
-- idle frames are left out.

-- The fields of a fake widget that the player sees.
local LOOK = { "__shown", "__alpha", "__points", "__w", "__h", "__scale", "__color", "__vertex", "__vertexAlpha",
    "__texture", "__atlas", "__texCoord", "__plainText", "__font", "__textColor", "__gradient", "__rotation",
    "__desaturated", "__desaturation", "__level", "__strata", "__sublevel", "__layer", "__value", "__min", "__max",
    "__barColor", "__barTexture", "__thickness", "__shadowColor", "__shadowOffset", "__justifyH", "__blend",
    "__horizTile", "__vertTile", "__orientation", "__reverse", "__vertexOffsets", "__swipeColor", "__ignoreParentAlpha" }

-- Numbers to ten digits: a sum rounded in another order draws the same. A list's items come first, in order, then
-- the named keys by name.
local function byText(a, b) return tostring(a) < tostring(b) end
local function show(v, depth)
    local kind = type(v)
    if kind == "number" then return ("%.10g"):format(v) end
    if kind ~= "table" then return tostring(v) end
    if rawget(v, "__type") or depth > 2 then return tostring(v) end
    local out, n, keys = {}, 0, nil
    while rawget(v, n + 1) ~= nil do
        n = n + 1
        out[n] = show(v[n], depth + 1)
    end
    for k in pairs(v) do
        if type(k) ~= "number" or k < 1 or k > n or k % 1 ~= 0 then
            keys = keys or {}
            keys[#keys + 1] = k
        end
    end
    if keys then
        if keys[2] then table.sort(keys, byText) end
        for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. show(v[k], depth + 1) end
    end
    return "{" .. table.concat(out, ",") .. "}"
end

-- An alpha never set draws as 1.
local function look(w)
    local out = {}
    for i, k in ipairs(LOOK) do
        local v = rawget(w, k)
        if v == nil then out[i] = k == "__alpha" and "1" or "nil" else out[i] = show(v, 0) end
    end
    return table.concat(out, "|")
end

-- Each Widget method that may change a widget notes, on its first call in the open stretch, the
-- widget's look before it.
local stretch
local tracking = false
local function track()
    if tracking then return end
    tracking = true
    for k, fn in pairs(stub.Widget) do
        if type(k) == "string" and type(fn) == "function" and not (k:find("^Get") or k:find("^Is") or k:find("^Has")
            or k:find("^Can")) then
            stub.Widget[k] = function(self, ...)
                local e = stretch
                if e and type(self) == "table" and e[self] == nil then e[self] = look(self) end
                return fn(self, ...)
            end
        end
    end
end

-- Where a widget draws: "preview" in the Settings Preview's world, "settings" elsewhere in the
-- window or in its popups and tooltips, else "live".
local function whereOf(w, win)
    local f = w
    while f do
        if f == win.specimen then return "preview" end
        if f == win.p.frame then return "settings" end
        local name = rawget(f, "__name")
        if name == "GameTooltip" or name == "PinnoUIDropdownList" then return "settings" end
        f = rawget(f, "__parent")
    end
    return "live"
end

local function nameOf(w)
    local n = rawget(w, "__name")
    if n then return n end
    local p = rawget(w, "__parent")
    return rawget(w, "__type") .. " in " .. tostring(p and (rawget(p, "__name") or rawget(p, "__type")) or "?")
end

-- One frame as the game runs it: OnUpdates, then the timers they started (C_Timer.After(0)).
local function liveFrame()
    step()
    stub.RunTimersOnce()
end

-- The widgets idle frames change, with box taking the keyboard and letting it go when given: the
-- gesture's comparison leaves them out.
local function noise(n, box)
    stretch = {}
    if box then box:SetFocus() end
    for _ = 1, n do liveFrame() end
    if box then box:ClearFocus() end
    for _ = 1, n do liveFrame() end
    local out = {}
    for w, before in pairs(stretch) do if look(w) ~= before then out[w] = true end end
    stretch = nil
    return out
end

-- held: widget -> look at the end of the gesture's input; first: widget -> look before the gesture
-- touched it; later: widget -> look before the end touched it. Per place: "step" when the input drew
-- every change, "release" when only the end did, "both" when the end changed more, "none" when
-- nothing the player sees changed. Returns that, and up to three widgets the end changed.
local function verdict(ns, win, first, held, later, quiet)
    local out, seen = {}, {}
    for _, where in ipairs({ "live", "preview" }) do out[where] = { drew = false, ended = false, what = {} } end
    for w, before in pairs(first) do
        local where = whereOf(w, win)
        local r = out[where]
        if r and not quiet[w] and held[w] ~= before then r.drew = true end
    end
    -- A group preview's world is fitted once more at the end: its well, its host and the scale the members
    -- stand in. What the members themselves draw must not change (test_parity_held_*).
    local group = (ns.Workspace.PreviewOf() or {}).group
    local function refit(w)
        if not group then return false end
        if w == group.stage then return true end
        local f = w
        while f and f ~= group.stage do
            if f == win.specimen then return true end
            f = rawget(f, "__parent")
        end
        return false
    end
    -- What hangs in a hidden frame is not seen; a frame the end hides hangs in one that shows.
    local function ended(w, was)
        if refit(w) then return end
        local p = rawget(w, "__parent")
        if type(p) == "table" and p.IsVisible and not p:IsVisible() then return end

        -- The burst's art takes the next drawing of its sheet by the clock.

        if type(p) == "table" and rawget(p, "drawing") and rawget(p, "art") == w and p:GetScript("OnUpdate") then return end
        local where = whereOf(w, win)
        local r = out[where]
        if r and not quiet[w] and look(w) ~= was then
            r.ended = true
            if #r.what < 3 then r.what[#r.what + 1] = nameOf(w) end
        end
    end
    for w in pairs(first) do seen[w] = true; ended(w, held[w]) end
    for w, before in pairs(later) do if not seen[w] then ended(w, before) end end
    local res = {}
    for where, r in pairs(out) do
        res[where] = (r.ended and (r.drew and "both" or "release")) or (r.drew and "step") or "none"
        res[where .. "What"] = table.concat(r.what, ", ")
    end
    return res
end

local function settle(stretchFirst)
    local held = {}
    for w in pairs(stretchFirst) do held[w] = look(w) end
    return held
end

-- Runs frames while an interrupt's shatter that touched holds still plays: a value sets the sample off, and it
-- plays on while the pointer rests. Returns settle's looks.
local function rested(touched)
    local playing = true
    while playing do
        playing = false
        for w in pairs(touched) do
            local p = rawget(w, "__parent")
            if type(p) == "table" and rawget(p, "shards") and p:GetScript("OnUpdate") then playing = true break end
        end
        if playing then liveFrame() end
    end
    return settle(touched)
end

-- The frames a page's preview may take to draw a held value on every member (WorkspaceGroupPreview.lua,
-- newTurns): one for each but the first, and one to stop.
local TURNS = { party = 4, raid = 10, portraits = 5 }

-- One slider: a held drag, then a value typed in its number box. Returns its record, or nil when
-- it takes no input.
local function liveOne(ns, n, module, s)
    local c = control(ns, module, s)
    local win, o = ns.Workspace.Window(), c.o
    if (o.disabled and o.disabled()) or (o.hidden and o.hidden()) or not c.hit:IsVisible() then return nil end
    local v0 = o.get()
    local set = o.set
    begin(n)
    local quiet = noise(3)

    -- The drag: down, then the pointer moves over six frames.
    local start = startOf(o, v0, s.name)
    button(true)
    onTrack(c, start)
    stretch = {}
    local first = stretch
    c.hit:GetScript("OnMouseDown")(c.hit, "LeftButton")
    local far = travel(o)
    for i = 1, 6 do
        onTrack(c, start + far * i / 6)
        liveFrame()
    end

    -- The pointer rests, still held. A preview of many members draws them in turn, one a frame.
    for _ = 1, TURNS[module] or 0 do liveFrame() end
    local typed = c.drag
    local now = o.get()
    local stored = type(typed) == "number" and type(now) == "number" and math.abs(now - typed) < 1e-6
    local held = rested(first)
    stretch = {}
    local later = stretch
    button(false)
    if c.hit:IsVisible() then c.hit:GetScript("OnMouseUp")(c.hit, "LeftButton") end
    liveFrame()
    liveFrame()
    stretch = nil
    local drag = verdict(ns, win, first, held, later, quiet)
    local public = {}
    for _, x in ipairs(n.last) do public[#public + 1] = x end
    local problems = putBack(ns, n, public, set, v0)
    stub.RunTimers()
    begin(n)

    -- The number box: a value typed, before Enter.
    local f = c.field
    local key = typed ~= nil and typed ~= v0 and typed or nil
    local typedRes = { live = "none", preview = "none", liveWhat = "", previewWhat = "" }
    if key ~= nil and f:IsVisible() then
        quiet = noise(2, f)
        stretch = {}
        first = stretch
        f:SetFocus()
        f:SetText((o.format and o.format(key)) or tostring(key))
        local changed = f:GetScript("OnTextChanged")
        if changed then changed(f, true) end
        liveFrame()
        held = rested(first)
        stretch = {}
        later = stretch
        f:ClearFocus()
        liveFrame()
        liveFrame()
        stretch = nil
        typedRes = verdict(ns, win, first, held, later, quiet)
        public = {}
        for _, x in ipairs(n.last) do public[#public + 1] = x end
        for _, p in ipairs(putBack(ns, n, public, set, v0)) do problems[#problems + 1] = p end
        stub.RunTimers()
    end
    return { name = s.name, drag = drag, typed = typedRes, stored = stored, problems = problems }
end

-- The live sweep of module's pages (only: a set of tab numbers, or nil; part: { k, n }, every nth
-- slider from the kth, or nil for all). Returns the records.
local function liveModule(module, only, part)
    track()
    local ns, _, n = world(module)
    ns.Workspace.HoldAhead(true)        -- a preview made ahead for another page is no draw of the slider's
    local records = {}
    local list = slidersOf(ns, module, only)
    -- One gesture first, unrecorded: the first press in a world wakes parts of it once (Daylight
    -- UI's focus frame), whatever the slider.
    for _, s in ipairs(list) do
        if liveOne(ns, n, module, s) then break end
    end
    for i, s in ipairs(list) do
        local r = (not part or (i - part[1]) % part[2] == 0) and liveOne(ns, n, module, s) or nil
        if r then records[#records + 1] = r end
    end
    ns.Workspace.Close()
    return records
end

-- One slider of module's page found by its name, held and dragged one value a frame: per frame,
-- whether its value changed and whether the live frames and the preview changed with it.
-- Returns the frames, each { changed, live, preview }.
local function liveSteps(module, name)
    track()
    local ns, _, n = world(module)
    local found
    for _, s in ipairs(slidersOf(ns, module)) do if s.name == name then found = s end end
    assert(found, "no slider " .. name)
    local c = control(ns, module, found)
    local win, o = ns.Workspace.Window(), c.o
    local quiet = noise(3)
    begin(n)
    local frames = {}
    button(true)
    local start = startOf(o, o.get(), name)
    onTrack(c, start)
    c.hit:GetScript("OnMouseDown")(c.hit, "LeftButton")
    local span = (o.max or 1) - (o.min or 0)
    for i = 1, 8 do
        onTrack(c, start + i * (o.step or 1) / span)
        local before = c.drag
        stretch = {}
        local touched = stretch
        liveFrame()
        stretch = nil
        local f = { changed = c.drag ~= before, live = false, preview = false }
        for w, was in pairs(touched) do
            local where = whereOf(w, win)
            if (where == "live" or where == "preview") and not quiet[w] and look(w) ~= was then f[where] = true end
        end
        frames[#frames + 1] = f
    end
    button(false)
    c.hit:GetScript("OnMouseUp")(c.hit, "LeftButton")
    ns.Workspace.Close()
    return frames
end

-- A slider or its number box that draws the live frame or the preview only at its end.
local function deferred(r)
    local out = {}
    if SLIDERS[r.name] and SLIDERS[r.name][3] == "release" then return out end -- DEPARTS.release
    for _, g in ipairs({ { "drag", r.drag }, { "typed", r.typed } }) do
        for _, where in ipairs({ "live", "preview" }) do
            local v = g[2][where]
            if v == "release" or v == "both" then
                out[#out + 1] = ("%s: %s draws the %s %s (end changed %s)"):format(r.name, g[1], where,
                    v == "release" and "only at its end" or "partly at its end", g[2][where .. "What"])
            end
        end
    end
    return out
end

-- Registers the live sweep of pages (each { module, only, what, part = { k, n } }).
local function registerLive(pages)
    local mine = {}
    for _, e in ipairs(pages) do mine[e[1]] = true end
    -- The Portraits page draws the Target's and the carriers' portraits only with one up.
    petOn, targetOn = mine.pet == true, mine.target == true or mine.portraits == true
    arenaOn = mine.arena == true or mine.portraits == true
    focusOn, totOn, focusTargetOn = mine.focus == true, mine.targettarget == true, mine.focustarget == true
    windowsOn = mine.windows == true
    for _, e in ipairs(pages) do
        local part = e.part
        local suffix = part and (" (part " .. part[1] .. " of " .. part[2] .. ")") or ""
        T.test("live drag: every slider on the " .. e[1] .. " pages" .. (e[3] or "") .. " draws the live frame and the"
            .. " preview at each held and typed value" .. suffix, function()
            local records = liveModule(e[1], e[2], part)
            local problems = {}
            print(("  live %s: %d sliders take input"):format(e[1], #records))
            for _, r in ipairs(records) do
                print(("    %s: drag live %s, preview %s; typed live %s, preview %s; stored while held %s"):format(r.name,
                    r.drag.live, r.drag.preview, r.typed.live, r.typed.preview, tostring(r.stored)))
                for _, p in ipairs(deferred(r)) do problems[#problems + 1] = p end
                for _, p in ipairs(r.problems) do problems[#problems + 1] = r.name .. ": " .. p end
            end
            table.sort(problems)
            T.eq(table.concat(problems, "\n  "), "", e[1] .. ": live while held")
        end)
    end
end

-- One slider or stepper of module's page found by its name: a number typed in its box, then Escape. Returns
-- the stored value at the start, typed and after Escape, the saved store's raw value before and
-- after (raw(ns); setup(ns) runs first), and the widgets still shown that the typing drew and Escape did not draw back
-- (Escape also closes the window, so what hides with it is left out).
local function escapeOne(module, name, raw, setup)
    track()
    local ns = world(module)
    if setup then setup(ns) end
    local found
    for _, s in ipairs((slidersOf(ns, module, nil, true))) do if s.name == name then found = s end end
    if not found then
        local all = {}
        for _, s in ipairs((slidersOf(ns, module, nil, true))) do all[#all + 1] = s.name end
        error("no slider " .. name .. " among " .. table.concat(all, "; "))
    end
    local c = control(ns, module, found)
    local o = c.o
    local v0 = o.get()

    -- One typing and Escape first, unrecorded: the first gesture in a world wakes parts of it. It
    -- types another value than the recorded one, so a frame it leaves undrawn is seen below.
    local function type1(box)
        box:SetFocus()
        local k = v0 + (o.step or 1) * 5
        if k > (o.max or k) then k = v0 - (o.step or 1) * 5 end
        box:SetText(tostring(k))
        box:GetScript("OnTextChanged")(box, true)
        liveFrame()
        box:GetScript("OnEscapePressed")(box)
        liveFrame()
        liveFrame()
    end
    type1(c.field)

    -- Escape closed the window (D13); the value is read again once it is open.
    c = control(ns, module, found)
    o = c.o
    local rawBefore = raw and raw(ns)
    local quiet = noise(3)
    stretch = {}
    local touched = stretch
    local f = c.field
    f:SetFocus()
    local key = v0 + (o.step or 1) * 3
    if key > (o.max or key) then key = v0 - (o.step or 1) * 3 end
    f:SetText(tostring(key))
    f:GetScript("OnTextChanged")(f, true)
    liveFrame()
    local typed = o.get()
    local atTyped = {}
    for w in pairs(touched) do atTyped[w] = look(w) end
    f:GetScript("OnEscapePressed")(f)
    liveFrame()
    liveFrame()
    stretch = nil
    local out = { start = v0, typed = typed, after = o.get(), raw0 = rawBefore, raw1 = raw and raw(ns), stale = {} }
    for w, was in pairs(touched) do
        local where = whereOf(w, ns.Workspace.Window())
        local now = look(w)
        if (where == "live" or where == "preview") and not quiet[w] and rawget(w, "__shown") and atTyped[w] ~= was
            and now ~= was then
            out.stale[#out.stale + 1] = nameOf(w)
        end
    end
    ns.Workspace.Close()
    return out
end

-- What the live frames draw across a gesture, for tests/helpers/escape_sweep.lua: begin() starts noting each
-- widget's look before it changes; stale() names the live widgets shown that look different, and
-- finish() ends it. Pieces of one frame are pooled, so two that swapped looks draw the same.
local watch = { track = track, frame = liveFrame, noise = noise }
function watch.begin()
    stretch = {}
    return stretch
end
function watch.finish() stretch = nil end
function watch.stale(touched, win, quiet)
    local count, names = {}, {}
    local function add(w, seen, n)
        if seen:sub(1, 4) ~= "true" then return end

        -- A texture just made for the pool has no place, so it draws nothing.
        if rawget(w, "__type") == "Texture" and seen:find("^true|[^|]*|{}|") then return end
        local key = tostring(rawget(w, "__parent")) .. "|" .. tostring(rawget(w, "__type")) .. "|" .. seen
        count[key] = (count[key] or 0) + n
        names[key] = nameOf(w)
    end
    local list = {}
    for w, was in pairs(touched) do
        if not quiet[w] and whereOf(w, win) == "live" then list[w] = was end
    end
    for w, was in pairs(list) do
        add(w, was, 1)
        add(w, look(w), -1)
    end
    local out = {}
    for key, n in pairs(count) do if n ~= 0 then out[#out + 1] = names[key] end end
    return out
end

return { former = registerFormer, PAGES = PAGES, FILES = FILES, details = detailSweep, register = register, retail = registerRetail, spread = registerSpread, live = registerLive, watch = watch,
    escape = function(module, name, raw, setup)
        targetOn, totOn = module == "target", module == "targettarget"
        focusOn, petOn = module == "focus", module == "pet"
        arenaOn, focusTargetOn = module == "arena", module == "focustarget"
        return escapeOne(module, name, raw, setup)
    end,
    liveSteps = function(module, name)
        targetOn = module == "target"
        return liveSteps(module, name)
    end }
