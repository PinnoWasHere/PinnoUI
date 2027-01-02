-- What only Forever has, and the tests of it. Run as retail, run.lua skips them. The rest of each file still runs.
-- A name ending in * covers every test that starts with it.
return {
    { why = "the swing timer is Forever only", -- PenUltimate UI: PlayerSwing.Supported, the game has no C_SwingTimer
      tests = {
          test_bug_preview_swing = { "*" },
          test_player_swing = { "*" },
          test_opacity_player_more = { "opacity: player, Swing timer*" },
          test_player_swing_controls = { "*" },
          test_player_swing_icon = { "*" },
          test_player_swing_joined = { "*" },
          test_player_swing_login = { "*" },
          test_player_apply = { "player hardening: a swing lane that fails to build leaves nothing registered, and disable stays clean" },
          test_bar_textures = { "bar textures: the joined swing timer" },
          test_fades = {
              "fades: every area of PenUltimate UI's goes with the campfire but the player's cast bar",
              "fades: the cast bar and swing timer follow the personal display, and stand still while unlocked",
              "fades: only a bar that stands on its own follows the display, and only when asked",
          },
          test_parity_inputs = {
              "parity: a hand turned on with the page open stands where the sample has it",
              "parity: a queued attack covers the hands until the next change, whatever setting it is",
              "parity: a queued attack also ends with a change stored past the page's binder",
          },
          test_parity_player3 = { "parity: every control of player Swing timer*" },
          test_parity_player12 = { "parity: every control of player Swing timer*" },
          test_parity_player10 = { "parity: every control of player Swing timer*" },
          test_parity_player8 = { "parity: every control of player Swing timer, hands on their own*" },
          test_parity_target3 = { "parity: every control of target Combo points*" },
          test_parity_portraits = { "parity: the weapons standing in on Portraits, Player are said under it" },
          test_player_assembly = {
              "assembly: V2 stands the power strip and the swing timer under the percent's end, the cast bar below them",
              "assembly: the swing timer 162 wide under the power strip, its top at the row's foot plus the 4 px attachment gap",
              "assembly: a swing reaching under the cast drops below the cast's texts",
              "assembly: with no cast the power strip and the swing keep their places; a cast moves nothing",
              "assembly: a profile that set the power's width keeps it; the cast fills the rest, the swing follows",
              "assembly: a profile that set the swing's gap keeps it",
              "assembly: a stored cast height or gap keeps winning under the row",
          },
          test_player_assembly_edges = {
              "edges: the owner's saved 290 x 33.33 profile and the default row draw as verified",
              "edges: debuffs clear the swing after detached hands are attached again with a 35 px main hand",
              "edges: a 180 px swing under a 120 px free power strip stays right-aligned at x -60",
              "edges: two lanes 40 wide with a 40 gap draw the gap as set, each lane a pixel at least",
              "edges: the joined housing under the row: 160 px inside 162, 96/52 lanes, the seam at 102",
              "edges: the joined split gap draws as set under the row, each lane a pixel at least",
          },
          test_player_assembly_row = {
              "row: a saved 290 x 33.33 V2 profile draws health 348x40, cast 178x14, power 162x14, swing at 186,61",
              "row: a profile that saved the swing on its own takes the row's place and width when attached again",
              "row: a cast and swing under a free power strip keep stored widths and add nothing to the frame",
              "row: debuffs below move with the frame's height and clear the swing under the row",
              "row: an oversized cast or swing width draws as set, over the power strip and past the body",
              "row: the width controls carry no drawn-limit note; the row's controls say why while off",
              "row: an interruption and an instant move neither the power strip nor the swing",
              "row: the reveal clips the strip and its texts and moves neither neighbour",
          },
          test_player_timing = {
              "timing: parts on their own keep Daylight UI's General scale when their mover is scaled",
              "timing: a cast's reveal makes no watcher function a frame once the swing timer has had its mover",
              "timing cast: the swing timer follows the cast's foot",
          },
          test_preview_reveal = {
              "reveal: every part of every preview opens a place that exists",
              "reveal: a click on each part of the Player and the Target opens its section",
          },
      } },
    { why = "the points on a target's frame and on nameplates are Forever only", -- Retail counts them in the class resources
      tests = {
          test_combo = { "*" },
          test_p3_preview_unit_parts = {
              "unit parts: the Combo points section shows the points on any class, dimmed while they are off",
              "unit parts: a rogue with combo points on sees them in every Target section",
          },
          test_combo_place = { "*" },
          test_opacity_target_more = { "opacity: target, Combo points: 100% is full and 0% is none" },
          test_lag_drag_bi = { "*" },
          test_combo_plate = {
              "combo plate: an empty fill, either color, ends where nothing draws",
              "combo plate: the row fades out on the plate it leaves, with the points it had",
              "combo plate: on dresses every pip in the C look at Daylight UI's size",
              "combo plate: a power tick on the same plate leaves the pieces; a new target takes them along",
              "combo plate: takes its own look settings and follows Daylight UI's colors and size",
              "combo plate: a class with no combo points says why",
              "combo plate fix2 B9: the full-row callbacks call nothing refused, look on or given back",
              "combo plate fix2 B9: a druid leaving Cat Form with a refused pip calls nothing refused",
              "plate readable: a lit pip is mostly pigment and an unlit one stays dark, at 0.64 and 0.5333",
              "plate readable: the plate's look and the Target's are set apart",
          },
          test_shells_units = {
              "lone unit frames: the personal display's bars wear it, its combo points do not",
          },
          test_unit_samples = {
              "unit samples: a rogue's target shows three sample points in the look, and its own row stays put",
              "unit samples: points on their own show with the sample and leave with it",
          },
          test_parity_inputs = {
              "parity: the Combo points section draws the points a live row has, on any class, form or place",
              "parity: combo points at another opacity than the live row's differ",
              "parity: what a preview cannot draw is said under it",
          },
          test_parity_plates = { "parity: nameplates, Combo points, a mage's tab draws what a rogue's does" },
          test_shared_media = {
              "shared media: a PenUltimate UI page showing a texture setting of Daylight UI's offers ours over their files and writes Daylight UI's",
          },
      } },
    { why = "the druid's form bars are Forever only", -- Daylight UI: DaylightUI_UnitFrames/DruidBars.lua
      tests = {
          test_druid_page = { "*" },
          test_druid_detached = { "*" },
          test_druid = {
              "druid bars: on dresses every shown row, in one leaning shell, the faces on the fill",
              "druid bars: every form and the model stay Daylight UI's, value for value",
              "druid bars: under, over, pills, detached, reversed and grown up are all dressed",
              "druid bars: secret Energy in a fight is dressed with no math on a secret",
              "druid bars: settings repaint; Custom edge and colors reach the rows",
              "druid bars: with PenUltimate UI's Player off, the page's Look section writes each druidBars key, repaints and resets",
              "druid bars: Daylight UI's bars off, or another class, leaves nothing to dress",
              "druid bars: the Player's nested mana stands down while Daylight UI's mana row shows",
              "druid bars: the nested mana follows the mana row with PenUltimate UI's dressing on too",
              "druid bars: the nested mana follows Daylight UI's own layout, with no event of PenUltimate UI's",
              "druid bars: in a fight a shift into a form with the mana row shows no nested mana",
              "druid bars: without Daylight UI's ShowsMana the nested mana works as before",
              "druid bars: Daylight UI's many-color pieces hide under the face and come back on release",
              "druid bars: hung under the frame, a full fill reaches the shell's far end",
              "druid bars: switched off while a hung row fades out, its anchors and secret widths are Daylight UI's",
              "druid bars: reversed, the secret base's colors run its own way into the gain",
              "druid bars: switched off while a row fades out, its gain is Daylight UI's again",
              "druid bars: a row without its power key is left Daylight UI's; the rows after it are dressed",
              "druid bars: a row that loses its secret pieces' fields is still given back whole",
              "druid bars: many colors that cannot be taken off leave the row Daylight UI's",
          },
          test_druid_attach = {
              "druid attach: under PenUltimate UI's Player at its width, scale and place, dressing on",
              "druid attach: under PenUltimate UI's Player at its width, scale and place, dressing off",
              "druid attach: the Player off gives the stack back to Daylight UI's own frame; on again takes it",
              "druid attach: a shift in a fight hangs the new rows on the Player at once",
              "druid attach: undressed, hung rows are whole with square ends at every slant, lean, paint, size and fill direction",
              "druid attach: the Player or PenUltimate UI off gives the hung rows back as Daylight UI drew them, at their levels",
              "druid attach: the dressing off while hung on the Player leaves the rows whole, one level over their holder",
          },
          test_bar_textures = {
              "bar textures: the druid form bars, and the predicted part Daylight UI colors flat",
          },
          test_opacity_class = { "opacity: druid bars: 100% is full and 0% is none" },
          test_parity_druid = { "*" },
          test_escape_sweep_p = { "*" },
          test_lag_drag_bf = { "*" },
          test_live_drag_o = { "*" },
          test_preview_isolation_druid = {
              "preview isolation: druidbars / Layout, round every draw",
              "preview isolation: druidbars / Look, round every draw",
          },
      } },
    { why = "the totem bar and a totem's element are Forever only", -- Daylight UI: totemTimersElements is hidden on retail
      tests = {
          test_action_keys = {
              "action keys: every totem bar button leans, with no dark frame over the end buttons and no shade at the edges",
              "action keys: the list's empty choice is a whole button",
              "action keys: the arrow tabs are plates in the bar's lines, and Daylight UI's again when off",
          },
          test_totems = {
              "totems: on houses each timer in graphite with its element's pigment, in the game's slot order",
              "totems: a recycled timer takes its new element; a new timer is housed after the game's update",
              "totems: a timer housed before Daylight UI first dresses it keeps its housing drawn",
              "totems: each layer's color, opacity and size follow their settings",
              "totems: in a fight the housing follows the game's updates with no blocked call",
              "totems: a secret slot with an ID to fall back on still reads as no element",
              "totems: the shadow draws at its own opacity, after every update",
              "totems: Daylight UI's Color by element off gives a neutral strip and no glow",
              "totems: each element's glow has its own color",
              "totems: with room to spare, the defaults draw whole",
              "totems: a reload in combat takes the timers once the fight ends, in each timer's element then",
          },
          test_totems_paper = {
              "totems paper: it is the default, and each timer's tag and rim take its element's color",
          },
          test_parity_totems = {
              "parity: totems, the four timers at the shipped settings, graphite",
              "parity: totems, every control, Timers",
          },
      } },
    { why = "last names are Forever only", -- PenUltimate UI: Daylight.StyleName
      tests = {
          test_unit_names = {
              "names: the player and the target carry their last names",
              "names: Daylight UI's Name style applies at once, to its own frame alone",
              "names: Total RP 3 learning a name draws it again",
              "names: focus and pet",
              "names: the target of target",
              "names: party members, by the party's own style",
              "names: raid members, by the raid's own style",
              "names: a long name is not cut to a number of letters, and its rail keeps to its width",
              "names: a preview's sample takes the Name style, a creature's name too",
          },
      } },
    { why = "Daylight UI's arena frames stay on retail", -- PenUltimate UI: Carriers.STAYS
      tests = {
          test_carriers = { "*" },
          test_lag_drag_bj = { "*" },
          test_lag_drag_bk = { "*" },
          test_lag_drag_bl = { "*" },
          test_lag_drag_former2 = { "lag drag: every slider on the arena pages that the comic look leaves off, on the look before it" },
          test_hidden_class = {
              "hidden class: the carrier's body, rail and texts are in the class color, for every class",
          },
      } },
    { why = "the campfire scene is Forever only", -- Daylight UI: DaylightUI_QoL/Campfire.lua
      tests = {
          test_fades = { "fades: the campfire takes the frames, and still shows a cast" },
      } },
    { why = "a pet's mood is Forever only", -- Daylight UI: DaylightUI_UnitFrames/Happiness.lua
      tests = {
          test_secondary_pet = { "pet: the mood's tooltip names the mood and its damage" },
      } },
    { why = "the Legacy window is Forever only", -- Daylight UI: Legacy/Module.lua
      tests = {
          test_window_insides_real = { "insides, Legacy: trees, challenges and their bars" },
      } },
    { why = "the Character window's Skills, PvP and Pet pages are Forever only", -- Daylight UI: retail has character, reputation and currency
      tests = {
          test_windows = {
              "windows: a list page's selected row, section rules and bars take B's roles",
              "windows: a standing's bar keeps its own color; own progress takes the class pair",
              "windows: every opacity is its own, and 0 draws nothing",
              "windows: switching from the game's Character window waits for Daylight UI's to be ready, with no error",
              "windows: a version check lost while on gives the whole window back, public pieces too, with no internal called",
              "windows: a piece that refuses to go back is tried again; the rest goes back and the paint stops",
              "windows: Daylight UI's palette changes keep hidden pieces hidden; off gives back its colors of now",
              "windows: textured bars: the track's texture and the fill's shading follow the opacities and go back",
              "windows: a Character scale change measures PenUltimate UI's pieces again",
              "windows: a secret alpha above Daylight UI's pieces is never kept or compared: that piece is left alone",
              "windows: the hooks starting on an open page leave a peer's title alone and fill the page only",
              "windows: each piece goes back with only its own internals; a missing one elsewhere holds nothing",
              "windows: PenUltimate UI's own piece that refuses to hide is tried again",
              "windows: work left after the timed tries is taken up at the next fight's end",
              "windows: another addon's MOD bar texture is hidden at a fill opacity of 0 and stays hidden",
              "windows: a first page fill that fails is tried again until the open page is dressed",
              "windows: a MOD shading held hidden at 0 shows as Daylight UI's fade now asks once the fill shows",
              "windows: a MOD shading held hidden at 0 stays hidden once Daylight UI drops the shared texture",
              "windows: off gives every MOD shading the state Daylight UI's own repaint gives it",
              "windows: selecting rows and giving them back draws no list and paints no bar beyond Daylight UI's own",
              "windows: off, the recorders and watchers keep nothing and Daylight UI's refreshes cost them nothing",
              "windows: Daylight UI's MOD pass reads nothing of PenUltimate UI's; a row selection makes no color objects",
              "windows: a palette change while dressed and a lost check leave the track following the palette",
              "windows: a check lost while a retry waits, or before the body's size changes, gives everything back",
              "windows: a selected row goes back with Colors.Line or List.PaintBar gone",
              "windows: PenUltimate UI's body or pane fill refusing its first IsShown off is still hidden",
              "windows: a pane fill or tab width that silently refuses to go back is tried until it is seen back",
              "windows: a gradient refused while a lost check gives the page back is drawn on the next try",
              "windows: a refused gradient watch is tried again, so a lost check draws the gradient back",
              "windows: the first fill waiting in a fight does not touch a protected row",
              "windows: a MOD shading at 0 stays hidden through Daylight UI's MOD pass with no hook on it",
              "windows: a first fill with the page's Refresh gone, or a callback that failed, is tried again",
              "windows review4: a closed-window equipment event costs little more than with the windows off",
              "windows review4: closed-window equipment cost with a shared bar texture stays near the windows off",
              "windows review4: Reputation's row and pane fills follow the fill opacity and keep their standing colors",
              "windows review4: Reputation's MOD fill shading follows the fill opacity",
              "windows: Reputation's picked row stands on the class plate and gives its words back",
              "windows: the Pet page's footer is in the title font, each word as wide as its own",
              "windows review4: the hunter's Pet XP bar takes the track and fill layers, and goes back as its page paints it",
              "windows review4: the Pet XP fill goes back as Widgets.BarAccent draws it, with Gradient bars off too",
              "windows review4: a secret error inside PenUltimate UI's own write leaves its counters unwound",
              "windows review4: at a checked version the window dressing never calls DUI.SafeReturn",
              "windows review4: off without DUI.SafeReturn or the Character namespace leaves no hook registered",
              "windows review4: a replaced slot or bar hook is retired, and on again hears Daylight UI's paints",
              "windows review5: the Pet XP shading follows the Pet hook, never the list-bar hook",
          },
      } },
    { why = "Forever's group finder; retail's is another window", -- Daylight UI: Lfg/Retail. tests/Windows/test_window_finder*.lua
      tests = {
          test_parts_lists_book = { "parts book: a group finder pick, hover and tab line wear the look" },
          test_window_fields = { "fields: the group finder's note, drawn by hand there, is a field too, and its line follows the game's box" },
          test_window_fields_review1 = { "fields review 1, 12: the pointer never lights the group finder's note, as in Daylight UI" },
          test_window_insides_perf = { "insides cost: the group finder opened and a group picked" },
          test_window_insides_real = { "insides, group finder: the list's headings, the picked group and its card" },
      } },
    { why = "retail's tracker keeps its dungeon section where the quests are hidden", -- Daylight UI: Tracker.CheckInstance
      tests = {
          test_windows_quests_tracker = { "instances: fold on entering, back on leaving" },
      } },
    { why = "the tracker's heading in its box's corner is Forever only", -- PenUltimate UI: Style.TRACKER.corner
      tests = {
          test_windows_tracker_preview = {
              "tracker: the heading's words stand on its block over Daylight UI's own, at any size",
              "tracker: the heading is seen once, whatever opacity or color Daylight UI gives its own",
              "tracker: with its badge off the live heading is Daylight UI's own text again",
              "tracker: the live list's title bar is as strong as its badge",
          },
      } },
    { why = "strikes that a dodge or parry opens are Forever only", -- Daylight UI: CdmWindow.lua's FAMILIES are empty on retail
      tests = {
          test_cooldown_keys = { "cooldown keys: a strike's time runs out along the shape, and its line survives the look going off" },
      } },
    { why = "weapon stones and oils in the Cooldown Manager are Forever only", -- Daylight UI: CdmCustom.lua builds none on retail
      tests = {
          test_cooldown_keys = { "cooldown keys: a weapon's enchant says which hand" },
      } },
    { why = "retail's game says which spec a player has", -- PenUltimate UI: Daylight.GameSpec
      tests = {
          test_class_icons = { "spec icons: your own follows your talents" },
      } },
    { why = "the snapshot is of Forever's classes", -- tests/data/style_snapshot.lua
      tests = {
          test_style = { "style: every token and resolved color matches the S1 snapshot" },
      } },
    { why = "damage over time still to come is drawn on Forever only", -- Daylight UI: Dots.lua
      tests = {
          test_plates_slant = {
              "slant: the shade of damage over time is PenUltimate UI's while the look is on, and leans with the printed end",
          },
          test_target_extras = {
              "target extras: Daylight UI's switches and colors, and its watch on your casts only while wanted",
              "target extras: the section holds every setting the signals draw from, once, and its preview shows each",
          },
      } },
    { why = "boss frames are retail only; the test's own fake game is built as Forever", -- PenUltimate UI: Boss.lua
      tests = {
          test_boss = { "boss: Forever has no boss units, so the module never builds" },
      } },
}
