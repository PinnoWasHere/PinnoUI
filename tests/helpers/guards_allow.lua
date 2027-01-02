-- Reviewed exceptions for the guard checks (tests/Core/test_guards.lua, which runs Daylight
-- UI's own guard file against PenUltimate UI's shipped files). Each entry needs a
-- reason a reviewer can check. Paths are as the plugin's .toc test sees them.
--
--   hooks       "file|object|Method"   a hook on a game object's method
--   setscript   "file|Name"            SetScript on a global frame name
--   pcalls      file -> count          bare pcalls a file still has; never raise one
--   itemTips    file -> reason         an item tooltip that skips Parts.ItemTip
--   rules       "file|rule-id"         a line a guard rule bans
--   media       name -> reason         a Media name Daylight UI doesn't ship

-- The plugin's own frames (PenUltimateUI*) may set their scripts by global name.
local setscript = setmetatable({}, { __index = function(_, key)
    local name = type(key) == "string" and key:match("|([%w_]+)$")
    return name ~= nil and name:find("^PenUltimateUI") ~= nil or nil
end })

return {
    hooks = {
        -- The game's own map and quest log (WindowMap.lua). They report nothing else when they lay a list out or change a page, and a hook after them
        -- writes no field, so the map opens in a fight.
        [require("stub").PLUGIN_DIR .. "Windows/WindowMap.lua|s.Contents|Layout"] =
            "the quest list was laid out: its rows go to their places in the same moment",
        [require("stub").PLUGIN_DIR .. "Windows/WindowMap.lua|Q.EventsFrame|Refresh"] =
            "the events list was filled",
        [require("stub").PLUGIN_DIR .. "Windows/WindowMap.lua|Q|ValidateTabs"] =
            "a tab came or went",
        [require("stub").PLUGIN_DIR .. "Windows/WindowMap.lua|Q|SetDisplayMode"] =
            "another page was opened",
        -- Where an addon's own window was put or let go (Render.WatchScreen), so its border is right on the screen's edge. Never a window
        -- the game named. An anchor in place of the hooks made a dragged window vanish (window-small-fixes).
        [require("stub").PLUGIN_DIR .. "Daylight.lua|q.count|SetPoint"] =
            "the stacks' place is the last thing Daylight UI sets on a nameplate's debuff, and it tells no plugin of one; its own text, which no layout reads",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|A|Place"] =
            "Daylight UI put a row of a nameplate's debuffs in its place: its own function, not the game's",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|A|ShowSample"] =
            "Daylight UI drew its sample plate's debuffs: its own function, not the game's",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|btn|Show"] =
            "Daylight UI's own plain button for a weapon enchant, shown as the last step of each layout; it tells no plugin in a raid",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|btn|SetPoint"] =
            "a buff of Daylight UI's test mode placed; its row gets the paper tag's room at once",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|fs|SetPoint"] =
            "the title of Daylight UI's own card while it is secret: GetPoint answers in secrets then, so the plain place it is given is noted, nothing written",
        [require("stub").PLUGIN_DIR .. "Look/Render.lua|f|SetPoint"] =
            "an addon's own window was placed; reads where it is on the next frame (window-small-fixes)",
        [require("stub").PLUGIN_DIR .. "Windows/WindowControls.lua|b.text|SetTextColor"] =
            "Daylight UI's own link (Widgets.Link): it writes its faint ink at each step of a hover, PenUltimate UI its own after (final-pass)",
        [require("stub").PLUGIN_DIR .. "Minimap/Minimap.lua|fs|SetTextColor"] =
            "Daylight UI's own zone name: the color it gives the name goes on the tag, PenUltimate UI writes the letters' after (comic-look)",
        [require("stub").PLUGIN_DIR .. "Look/Render.lua|f|StopMovingOrSizing"] =
            "an addon's own window was dropped; reads where it is on the next frame (window-small-fixes)",
        -- Daylight UI's banner texts and pictures (docs/tasks/text-banners.yaml): it writes their words and colors as each shows, and
        -- PenUltimate UI writes its own after, or keeps them to give back. They run only while a banner is drawn.
        [require("stub").PLUGIN_DIR .. "Popups/Banners.lua|r|SetText"] =
            "Daylight UI's banner texts; its accent's color codes are taken out, a secret text is passed whole (text-banners)",
        [require("stub").PLUGIN_DIR .. "Popups/Banners.lua|r|SetPoint"] =
            "Daylight UI's own banner words; where it puts them last is kept to give back (text-banners)",
        [require("stub").PLUGIN_DIR .. "Popups/Banners.lua|r|ClearAllPoints"] =
            "Daylight UI's own banner words; where it puts them last is kept to give back (text-banners)",
        [require("stub").PLUGIN_DIR .. "Popups/Banners.lua|lead|SetAlpha"] =
            "Daylight UI's own banner words; PenUltimate UI's card under them fades as they do (text-banners)",
        [require("stub").PLUGIN_DIR .. "Popups/Banners.lua|bar|SetValue"] =
            "Daylight UI's bar on a banner; PenUltimate UI's card fills to the same value (text-banners)",
        [require("stub").PLUGIN_DIR .. "Popups/Banners.lua|a.bar|SetTimerDuration"] =
            "Daylight UI's own bar on its crowd control alert; the card's bar takes the same duration, never read (text-banners)",
        [require("stub").PLUGIN_DIR .. "Popups/Banners.lua|a.bar|SetShown"] =
            "Daylight UI's own bar on its crowd control alert; whether the effect has an end (text-banners)",
        [require("stub").PLUGIN_DIR .. "Popups/RollCards.lua|parts.bar|SetValue"] =
            "Daylight UI's own timer on a loot roll card; PenUltimate UI's bar over it fills to the same value (lane-look-rolls)",
        [require("stub").PLUGIN_DIR .. "Popups/FlightLook.lua|f.bar|SetValue"] =
            "Daylight UI's own flight timer line; PenUltimate UI's bar over it fills to the same value (text-banners)",
        [require("stub").PLUGIN_DIR .. "Popups/HeadLook.lua|f.words|SetFrameLevel"] =
            "Daylight UI's own talking head; its pieces' order from the back is set again with the words' (Study 078)",
        [require("stub").PLUGIN_DIR .. "Popups/HeadLook.lua|f.panel|SetHeight"] =
            "Daylight UI's own talking head bar; PenUltimate UI's lines follow its height as it opens (Study 078)",
        [require("stub").PLUGIN_DIR .. "Popups/HeadLook.lua|f.bar|SetTimerDuration"] =
            "Daylight UI's own voice line; PenUltimate UI's takes the same duration, never read (Study 078)",
        [require("stub").PLUGIN_DIR .. "Popups/HeadLook.lua|f.bar|SetValue"] =
            "Daylight UI's own voice line; PenUltimate UI's fills to the same value (Study 078)",
        -- Daylight UI's own Movers table, not a game object: Recheck is where it makes and shows
        -- a mover's handle (Movers.lua:2158-2170), so the Player's mover cap follows it there.
        -- Daylight UI's druid form bars table, not a game object: Update lays out and paints every
        -- shown row (DruidBars.lua:610-727), so PenUltimate UI dresses the rows right after it.
        [require("stub").PLUGIN_DIR .. "Daylight.lua|kind|name"] =
            "the methods table of Daylight UI's boss timeline views, not a game object, which its own hooks do not reach; the look is drawn after each step (Study 078)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|B|Update"] =
            "Daylight UI's druid bars table; dresses the rows each layout paints (p2-druid)",
        -- The same table: Values makes the secret Energy's numbers as Furor's cap rises (DruidBars.lua:246-313, 315-364).
        [require("stub").PLUGIN_DIR .. "Daylight.lua|B|Values"] =
            "Daylight UI's druid bars table; a dressed row's new numbers take the numbers font (druid-bars-finish)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|S|ApplyFont"] =
            "Daylight UI's own Style.ApplyFont, a plain table: a window's words take the Window font after each write",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|P|Check"] =
            "Daylight UI's own Profiles.Check, a plain table: an old raid place in a shared profile is handed on "
            .. "before Profiles.Fit fits it",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|M|Recheck"] =
            "Daylight UI's mover table; caps the handle Recheck makes or shows (D8 round 2, E)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|M|OpenEditor"] =
            "Daylight UI's mover table; hangs the editor under the drawn part of a raid handle (raid-movers fix2)",
        -- Daylight UI's nameplate Manager table, not a game object: Refresh lays every plate out after one of
        -- its settings changed (Manager.lua:736-752), and a zoomed one's edges are put right there, never on a tick.
        [require("stub").PLUGIN_DIR .. "Daylight.lua|M|Refresh"] =
            "Daylight UI's nameplate manager; a zoomed plate gets its first layout's rounding again (p3-preview-surfaces fix 1)",
        -- Daylight UI's nameplate Plate table, not a game object: whether a plate was laid out in a zoom, noted as it
        -- is, so that Refresh above puts only those right.
        [require("stub").PLUGIN_DIR .. "Daylight.lua|P|Layout"] =
            "Daylight UI's nameplate Plate table; notes the size a plate was laid out in (p3-preview-surfaces fix 2)",
        -- Daylight UI's unit frame table, not a game object: ConfigureColors fills the dispel colors its
        -- aura icons are drawn from, after SettingChanged in a batch, a held slider step or a fight.
        [require("stub").PLUGIN_DIR .. "Daylight.lua|UF|ConfigureColors"] =
            "Daylight UI's unit frame table; learns when its icons' dispel colors changed (live-aura-style fix 1)",
        -- Daylight UI's chat Box table, not a game object: HideTabs(false) runs once the plugin
        -- holding the tabs lets go (API.lua:3584-3588), so a refused claim retries then, never on a tick.
        [require("stub").PLUGIN_DIR .. "Daylight.lua|B|HideTabs"] =
            "Daylight UI's chat Box table; learns when the chat tabs come free (p1-chat round three)",
        -- Daylight UI's Widgets table, not a game object: IconDrop runs for each icon hold
        -- API.Off ends (API.lua:181-183), so a refused icon hide retries then, never on a tick.
        [require("stub").PLUGIN_DIR .. "Daylight.lua|W|IconDrop"] =
            "Daylight UI's Widgets table; learns when a chat header icon comes free (p1-chat-icons)",
        -- Daylight UI's nameplate Plate table, not a game object: the enemy plates look again
        -- whenever Daylight UI does, after its eligibility recheck (UpdateFriendly), each layout
        -- (Layout), the target flag (UpdateTarget), the rank mark (UpdateDragon) and the name's
        -- placement (PlaceSpots); Daylight.Plates.HOOKS names them with their pin lines.
        [require("stub").PLUGIN_DIR .. "Daylight.lua|P|method"] =
            "Daylight UI's nameplate Plate table; follows its rechecks, layouts, target flag, rank and name placement (p2-plates redesign)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|C|Painted"] =
            "Daylight UI's nameplate Cast table; PenUltimate UI's cast bar on a plate takes each new color and state (study 099)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|C|Layout"] =
            "Daylight UI's nameplate Cast table; the texts go in past the slant after it places them (study 099)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|I|PaintLook"] =
            "Daylight UI's Interrupt table; the only word that an interrupt came off cooldown in the middle of a cast (study 099)",
        -- The name's and level's font strings on a Daylight UI plate (public Paint parts): SetText
        -- mirrors their text into the rail, a secret name passed whole; the name's SetAlpha records
        -- the alpha Daylight UI gives it (Plate.lua:1678) so release puts it back. A no-op on a
        -- plate PenUltimate UI does not draw.
        -- The Cooldown Manager's icons (Daylight.lua watch, hookCdm; study 071).
        [require("stub").PLUGIN_DIR .. "Daylight.lua|cd|name"] =
            "an icon's cooldown got a new time or none; PenUltimate UI only redraws its own tab and line, and passes no time on (study 071)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|fs|SetText"] =
            "Daylight UI's own key text on an icon (Cooldowns.StyleKey); shows or hides PenUltimate UI's tag under it (study 071)",
        [require("stub").PLUGIN_DIR .. "Look/Burst.lua|fs|method"] =
            "the copies that make big lettering's heavy line take their text's words, opacity, parent and visibility",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|fs|method"] =
            "SetText and SetAlpha on a Daylight UI plate's name and level strings; mirrors text, keeps alpha (p2-plates)",
        -- The minimap strip's slot texts (Minimap.lua watchText): FontStrings Daylight UI made on
        -- PenUltimate UI's own frame. Daylight UI writes its color codes again in a layout and a gold
        -- count, where no paint runs (DataTexts.lua 1940-1942, 2148); the hook takes them out at
        -- once, in place of a restyle ticker. Only those texts are hooked.
        [require("stub").PLUGIN_DIR .. "Minimap/Minimap.lua|fs|SetText"] =
            "the minimap strip's own slot texts; removes Daylight UI's color codes after each write (p1-minimap)",
        -- The info panel's box shells (Minimap.lua hookShell): Daylight UI frames PenUltimate UI hides
        -- while its minimap is on. The post-hooks only note the state Daylight UI asks, also a
        -- Hide on a hidden shell that fires no OnHide, so the end of the cover puts that back.
        [require("stub").PLUGIN_DIR .. "Minimap/Minimap.lua|s|Show"] =
            "the info panel's box shells; notes the state Daylight UI asks while covered (p1-minimap round one)",
        [require("stub").PLUGIN_DIR .. "Minimap/Minimap.lua|s|Hide"] =
            "the info panel's box shells; notes the state Daylight UI asks while covered (p1-minimap round one)",
        [require("stub").PLUGIN_DIR .. "Minimap/Minimap.lua|s|SetShown"] =
            "the info panel's box shells; notes the state Daylight UI asks while covered (p1-minimap round one)",
        -- Daylight UI's own button state (Buttons.Watch): the tables Widgets.ButtonLook and Widgets.Trace keep beside a button, and the
        -- background texture its Skins put on a page, art or icon button. PenUltimate UI's housing follows. A button is followed once it was drawn, and
        -- each returns at once while the look is off.
        [require("stub").PLUGIN_DIR .. "Daylight.lua|d.s|Paint"] =
            "a button of Daylight UI's painted; hides its lit line again and draws PenUltimate UI's housing (global-controls)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|d.s|Light"] =
            "a button of Daylight UI's hovered or left; the housing's hover follows (global-controls)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|d.trace|Snap"] =
            "a button hidden under the pointer; the housing's hover ends (global-controls)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|d.pieces[d.again]|Show"] =
            "the Skins' own background on a button shown by a style change; hidden again under PenUltimate UI's (global-controls)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|d.frame|name"] =
            "Enable, Disable and SetEnabled of a button Daylight UI or a plugin made, never a game's or a protected one; an addon can turn it off with no paint (global-controls fix 1)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|t|name"] =
            "Daylight UI's own tables (Buttons.Follow): Widgets.ButtonLook, Win.Parts.Tone, the Skins' Kit.Shell, Kit.Paint and WindowScale.Apply; learns of each button made, for the session (global-controls fix 1). "
            .. "Controls.Follow: Widgets.SwitchLook, SliderLook, Slider, InputLook, dropdown, OpenMenu, CloseMenu and Kit.Dropdown, Shell, BareButton, Paint. "
            .. "Controls.Watch, on a control once drawn: the state tables' SetOn, Fill and Paint, a knob texture's SetSize, a background's Show, an Ace3 "
            .. "widget's SetDisabled and Fire, OnHide of a slider or a dropdown that is not protected, and OnMenuOpened and OnMenuClosed of a game's dropdown that is not protected (global-controls-step2). "
            .. "Fields, chips and tabs: Widgets.Chip, TabLook, Kit.SideTab, Kit.Tab, TestBox.Layout, the group finder's Listing.LendNote and Glow, and an icon tab's picked mark, a texture (global-controls-step3)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|W|Round"] =
            "Daylight UI's Widgets table, not a game object; the last frame drawn on is the chip Widgets.Chip made, for a hook gets no return value (global-controls-step3)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|t.box|Refresh"] =
            "Daylight UI's own table for unlock mode's and test mode's box; the rows that changed are drawn again (global-controls-step3)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|holder|SetScript"] =
            "Daylight UI's own box behind a menu of the game's, never the menu: it takes a new OnUpdate as the menu is dressed, and the comic colors follow",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|row|Show"] =
            "a row of Daylight UI's own open list, filled again; PenUltimate UI's marks are drawn on it (global-controls-step2)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|row.hl|Show"] =
            "that row's hover wash, a texture; the row under the pointer is drawn (global-controls-step2)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|row.hl|Hide"] =
            "that row's hover wash, a texture; the row is drawn at rest (global-controls-step2)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|row.hl|SetShown"] =
            "that wash shown or hidden at once, as a guild menu's secure buttons do; the row is drawn so (global-controls-step2 fix1)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|menu|SetWidth"] =
            "the open list's popup, as Daylight UI opens it again; its rows are then drawn once, when it has filled them (global-controls-step2 fix1)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|tr|Draw"] =
            "Daylight UI's own table, a dressed button's hover trace; its strips take the hover edge's color after each step, and it returns at once while the look is off (button-highlights)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|P|PickWash"] =
            "Daylight UI's own window parts table, no object: every picked row, tile and tab ends there",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|n.Layout|PaintRow"] =
            "Daylight UI's own bags layout table, no object: every list row is filled there",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|W|GlowAround"] =
            "Daylight UI's own table; the lights it runs round a dressed button take the hover edge's color, for the session (button-highlights)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|b.slope|SetColorTexture"] =
            "Daylight UI's own line, a speech bubble's tail; its last paint, after which PenUltimate UI's outline is laid, and it returns at once while the look is off (lane-look-bubble)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|b.words|SetText"] =
            "Daylight UI's own words on its stand-in for a speech bubble, on UIParent; what it says is kept, so a new line is told from one drawn again",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|b.words|SetTextColor"] =
            "the same words; the game's color for the line is kept: it tells the kind of talk",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|tr|To"] =
            "a Skins button hovered or left; the housing's hover follows (global-controls)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|tr|Snap"] =
            "a Skins button hidden under the pointer; the housing's hover ends (global-controls)",
        [require("stub").PLUGIN_DIR .. "InfoBars/DataBar.lua|live.line|SetVertexColor"] =
            "Daylight UI's own texture, the data bar's line; a color or opacity the player picked is put on again after Daylight UI or the windows color it, and it returns at once with none picked (databar-page)",
        [require("stub").PLUGIN_DIR .. "InfoBars/DataBar.lua|live.line|SetGradient"] =
            "Daylight UI's own texture, the data bar's line; as SetVertexColor above, for an accent of two colors (databar-page)",
        -- A header line or the data bar's line and tab (Shells.lua tap), Daylight UI's own textures that
        -- PenUltimate UI recolors and sizes. The post-hooks only record Daylight UI's own writes, so
        -- the line goes back as it last drew it, at once in a fight. Given back, they return at once.
        [require("stub").PLUGIN_DIR .. "Windows/Shells.lua|r|SetVertexColor"] =
            "a recolored Daylight UI accent line; records Daylight UI's own color writes (global-shell fix1, 2)",
        [require("stub").PLUGIN_DIR .. "Windows/Shells.lua|r|SetGradient"] =
            "a recolored Daylight UI accent line; records Daylight UI's own gradient writes (global-shell fix1, 2)",
        [require("stub").PLUGIN_DIR .. "Windows/Shells.lua|r|SetHeight"] =
            "a sized Daylight UI header line; records Daylight UI's own height (global-shell fix1, 11)",
        -- A Daylight UI texture the Windows hooks recolor (a tab line, section rule, row wash or
        -- edge, an own-progress fill, a header line): the post-hooks only record Daylight UI's own
        -- writes to its color while PenUltimate UI dresses it or owes it back, so it can be drawn back
        -- as Daylight UI drew it without calling an internal (a lost version check), and so off
        -- can see the header lines repainted. Given back, they return at once.
        [require("stub").PLUGIN_DIR .. "Windows/Windows.lua|t|SetVertexColor"] =
            "a recolored Daylight UI window texture; records Daylight UI's own color writes (p3-window-shell review 2, B and E)",
        [require("stub").PLUGIN_DIR .. "Windows/Windows.lua|t|SetGradient"] =
            "a recolored Daylight UI window texture; records Daylight UI's own gradient writes (p3-window-shell review 2, B and E)",
        -- A Daylight UI window piece the Windows hooks hide (the shell, a bar track under its
        -- stand-in, a MOD shading at a fill opacity of 0, a pane fill, PvP card, footer rule or gear
        -- edge): the post-hooks note the shown state Daylight UI asks while PenUltimate UI holds it, hide
        -- one Daylight UI shows again, and give it back in that state. Given back, they return at once.
        [require("stub").PLUGIN_DIR .. "Windows/Windows.lua|obj|Show"] =
            "a hidden Daylight UI window piece; notes the state Daylight UI asks while held (p3-window-shell review 3)",
        [require("stub").PLUGIN_DIR .. "Windows/Windows.lua|obj|Hide"] =
            "a hidden Daylight UI window piece; notes the state Daylight UI asks while held (p3-window-shell review 3)",
        [require("stub").PLUGIN_DIR .. "Windows/Windows.lua|obj|SetShown"] =
            "a hidden Daylight UI window piece; notes the state Daylight UI asks while held (p3-window-shell review 3)",
        -- A closed Daylight UI window the Chromatic look dresses: a look change leaves its body
        -- stale, and the post-hooks paint the body as it shows. Its OnShow is Daylight UI's SetScript, which would
        -- drop a script hook. They return at once unless the windows are on and it is stale.
        [require("stub").PLUGIN_DIR .. "Windows/Windows.lua|f|Show"] =
            "a closed Daylight UI window dressed as it shows (p3-window-reach design 5)",
        [require("stub").PLUGIN_DIR .. "Windows/Windows.lua|f|SetShown"] =
            "a closed Daylight UI window dressed as it shows (p3-window-reach design 5)",
        -- A dressed window's header rule: a window that hides its header hides its rule after its
        -- repaint (Bags' ApplyHeader), so the header tint follows the rule's shown state. They
        -- return at once unless the windows are on and the rule's window is dressed.
        [require("stub").PLUGIN_DIR .. "Windows/Windows.lua|r|Show"] =
            "a dressed window's header rule; the header tint follows its shown state (p3-window-reach review 1, finding 5)",
        [require("stub").PLUGIN_DIR .. "Windows/Windows.lua|r|Hide"] =
            "a dressed window's header rule; the header tint follows its shown state (p3-window-reach review 1, finding 5)",
        [require("stub").PLUGIN_DIR .. "Windows/Windows.lua|r|SetShown"] =
            "a dressed window's header rule; the header tint follows its shown state (p3-window-reach review 1, finding 5)",
        -- The journal's list and quest page: either one shown brings the journal's shared body to
        -- that page's switch (Journal.ShowList and ShowQuest show the page after setting S.page).
        -- It returns at once unless the windows are on and a journal hook is made.
        [require("stub").PLUGIN_DIR .. "Windows/Windows.lua|p|Show"] =
            "a journal page shown; the shared body follows its switch (p3-quests review 1, finding 1)",
        -- A journal footer button (Widgets.Button): its hover repaints PenUltimate UI's housing under
        -- it, and being shown, turned off or on asks for a repaint on the next frame. Method
        -- hooks, not scripts: in controller mode the journal sits inside the world map, where a
        -- script of PenUltimate UI's would run inside the game's opening of it (p3-gamewindow review 1,
        -- finding 6). They return at once unless the windows are on and the quest page is dressed.
        [require("stub").PLUGIN_DIR .. "Windows/Windows.lua|b|Show"] =
            "a journal footer button shown; its housing follows on the next frame (p3-gamewindow review 1, 6)",
        [require("stub").PLUGIN_DIR .. "Windows/Windows.lua|b|SetShown"] =
            "a journal footer button shown; its housing follows on the next frame (p3-gamewindow review 1, 6)",
        [require("stub").PLUGIN_DIR .. "Windows/Windows.lua|b|SetEnabled"] =
            "a journal footer button turned off or on; its housing follows on the next frame (p3-gamewindow review 1, 6)",
        [require("stub").PLUGIN_DIR .. "Windows/Windows.lua|b|Hover"] =
            "a journal footer button's hover (Daylight UI's own, from its OnEnter and OnLeave); its housing's hover follows (p3-gamewindow review 1, 6)",
        [require("stub").PLUGIN_DIR .. "Windows/Windows.lua|b|SetOff"] =
            "a journal footer button turned off or on; its housing follows on the next frame (p3-gamewindow review 1, 6)",
        -- The quest journal's frame placed, sized, scaled or moved to another parent
        -- (Journal.Follow): its quiet body follows on the next frame. It returns at once unless
        -- the windows are on and the journal's body shows.
        [require("stub").PLUGIN_DIR .. "Windows/Windows.lua|j|SetPoint"] =
            "the quest journal placed; its quiet body follows on the next frame (p3-gamewindow review 1, 6)",
        [require("stub").PLUGIN_DIR .. "Windows/Windows.lua|j|SetAllPoints"] =
            "the quest journal placed; its quiet body follows on the next frame (p3-gamewindow review 1, 6)",
        [require("stub").PLUGIN_DIR .. "Windows/Windows.lua|j|SetParent"] =
            "the quest journal moved into or out of the map; its quiet body follows on the next frame (p3-gamewindow review 1, 6)",
        [require("stub").PLUGIN_DIR .. "Windows/Windows.lua|j|SetSize"] =
            "the quest journal sized; its quiet body follows on the next frame (p3-gamewindow review 1, 6)",
        [require("stub").PLUGIN_DIR .. "Windows/Windows.lua|j|SetScale"] =
            "the quest journal scaled; its quiet body follows on the next frame (p3-gamewindow review 1, 6)",
        -- A row's hover wash taken while Daylight UI's own ease runs on it: PenUltimate UI's wash
        -- follows that ease's alpha to its end. It returns at once unless the wash is held and
        -- following (until Daylight UI's next Show, Hide, SetShown or Parts.Light of it).
        [require("stub").PLUGIN_DIR .. "Windows/Windows.lua|tex|SetAlpha"] =
            "a hover wash taken mid-ease; PenUltimate UI's wash follows Daylight UI's ease to its end (p3-quests review 2)",
        -- The game's Professions overview (retail): the post-hooks only draw PenUltimate UI's pieces again.
        [require("stub").PLUGIN_DIR .. "Windows/WindowProfessions.lua|b|SetChecked"] =
            "a spell of the Professions overview; its line follows whether its window is open",
        [require("stub").PLUGIN_DIR .. "Windows/WindowProfessions.lua|f|Update"] =
            "the Professions overview; its colors and bars again after the game's own update of them",
        -- A status bar of a page of the game's (retail): the post-hooks only copy its words to PenUltimate UI's text over them.
        [require("stub").PLUGIN_DIR .. "Windows/GamePage.lua|words|SetText"] =
            "the words on a status bar of the game's; PenUltimate UI's text over them says the same",
        [require("stub").PLUGIN_DIR .. "Windows/GamePage.lua|words|SetFormattedText"] =
            "the words on a status bar of the game's; PenUltimate UI's text over them says the same",
        [require("stub").PLUGIN_DIR .. "Windows/GamePage.lua|b|SetText"] =
            "a button of one of retail's windows; its word is copied to PenUltimate UI's text over it",
        [require("stub").PLUGIN_DIR .. "Windows/GamePage.lua|bar|SetVisibleExtentPercentage"] =
            "a scrollbar of one of retail's windows; the post-hook only hides PenUltimate UI's bar where nothing scrolls",
        -- Retail's adventure guide and collections: each post-hook only lays out or paints PenUltimate UI's pieces again.
        [require("stub").PLUGIN_DIR .. "Windows/WindowGuideJourneys.lua|b|UpdateHighlightForState"] =
            "a card of the retail Journeys list shows its pictures again under the pointer: they stay out of sight (Study 078)",
        [require("stub").PLUGIN_DIR .. "Windows/WindowGuideJourneys.lua|journal().instanceSelect.GreatVaultButton|UpdateHighlightForState"] =
            "the Great Vault button of the retail adventure guide does the same",
        [require("stub").PLUGIN_DIR .. "Windows/WindowGuideJourney.lua|p|Refresh"] =
            "a journey was opened or its progress changed: the page follows",
        [require("stub").PLUGIN_DIR .. "Windows/WindowGuideJourney.lua|p|OnTrackUpdate"] =
            "the row of levels moved or another level was picked: the plates and the rewards follow",
        [require("stub").PLUGIN_DIR .. "Windows/WindowGuideJourney.lua|b|UpdateHighlightForState"] =
            "the companion's button on an encounter's journey shows its pictures again under the pointer: they stay out of sight",
        [require("stub").PLUGIN_DIR .. "Windows/WindowGuideJourney.lua|p[key]|SetSelection"] =
            "the game centers the picked level: the ends of the row keep seven in sight",
        [require("stub").PLUGIN_DIR .. "Windows/WindowGuideSets.lua|s|ConfigureItemButton"] =
            "the game learned what a piece of an item set is and colored it: PenUltimate UI's card is painted again",
        [require("stub").PLUGIN_DIR .. "Windows/WindowGuideLog.lua|b|UpdateStateInternal"] =
            "a kind in the retail Traveler's Log was picked or left: PenUltimate UI's plate follows",
        [require("stub").PLUGIN_DIR .. "Windows/WindowGuideLog.lua|b|key"] =
            "an activity of the retail Traveler's Log was filled, opened or tracked: PenUltimate UI's card follows",
        [require("stub").PLUGIN_DIR .. "Windows/WindowGuideLog.lua|m|SetActivities"] =
            "the retail Traveler's Log was filled again: PenUltimate UI counts its activities by kind",
        [require("stub").PLUGIN_DIR .. "Windows/WindowGuideLog.lua|m|SetCurrentPoints"] =
            "the month's points moved on: PenUltimate UI's bar and rewards follow",
        [require("stub").PLUGIN_DIR .. "Windows/WindowGuideLog.lua|m|UpdateTime"] =
            "the days left of the month, which PenUltimate UI shows beside the window's title",
        [require("stub").PLUGIN_DIR .. "Windows/WindowJournals.lua|r.MountCount.Count|SetText"] =
            "retail's count of mounts, which PenUltimate UI shows beside the window's title",
        [require("stub").PLUGIN_DIR .. "Windows/WindowPets.lua|r.PetCount.Count|SetText"] =
            "retail's count of pets, which PenUltimate UI shows beside the window's title",
        [require("stub").PLUGIN_DIR .. "Windows/WindowWardrobe.lua|b|SetSelected"] =
            "a set's row in retail's Appearances; its plate follows the picked one",
        [require("stub").PLUGIN_DIR .. "Windows/WindowHousing.lua|f|SetTab"] =
            "another page of retail's housing dashboard; its tabs and title follow",
        [require("stub").PLUGIN_DIR .. "Windows/WindowHousing.lua|f|UpdateSizeToContent"] =
            "the game sizes the dashboard by its page; it goes back to the drawing's",
        [require("stub").PLUGIN_DIR .. "Windows/WindowHousing.lua|content|UpdateTabs"] =
            "the House page's two tabs as the game has just made them; they take their plates",
        [require("stub").PLUGIN_DIR .. "Windows/WindowHousing.lua|content.TabSystem|Layout"] =
            "the game lays its two tabs again; they go back to their places",
        [require("stub").PLUGIN_DIR .. "Windows/WindowHousing.lua|content.TabSystem|SetTabVisuallySelected"] =
            "another of the two tabs picked; their color follows",
        [require("stub").PLUGIN_DIR .. "Windows/WindowHousingLevel.lua|p|key"] =
            "another house or level picked, or the track moved; the page's words and numbers follow",
        [require("stub").PLUGIN_DIR .. "Windows/WindowHousingLevel.lua|p.TrackFrame|SetSelection"] =
            "the game centers the picked level; the row goes back to its place",
        [require("stub").PLUGIN_DIR .. "Windows/WindowHousingLevel.lua|p.RewardsFrame|Layout"] =
            "a level's rewards as the game has just laid them; they go in the drawing's rows",
        [require("stub").PLUGIN_DIR .. "Windows/WindowHousingLevel.lua|p.TeleportToHouseButton|UpdateState"] =
            "what the way home says and whether it can be clicked, once the game knows",
        [require("stub").PLUGIN_DIR .. "Windows/WindowHousingWork.lua|own.Icon|SetTexture"] =
            "a reward's picture, which the game loads a moment later; PenUltimate UI's takes it",
        [require("stub").PLUGIN_DIR .. "Windows/WindowHousingWork.lua|b|key"] =
            "a task opened, closed or followed; its marks follow",
        [require("stub").PLUGIN_DIR .. "Windows/WindowHousingWork.lua|p|RefreshInitiativeTab"] =
            "the endeavor as the game has just filled it; the page follows",
        [require("stub").PLUGIN_DIR .. "Windows/WindowHousingWork.lua|p|SetCurrentPoints"] =
            "the endeavor's progress; the bar and its rewards follow",
        [require("stub").PLUGIN_DIR .. "Windows/WindowHousingCatalog.lua|b|UpdateVisuals"] =
            "a piece's tile as the game has just filled it; its look follows",
        [require("stub").PLUGIN_DIR .. "Windows/WindowHousingCatalog.lua|c.Categories|key"] =
            "the kinds of decor as the game has just laid them; they go back to their places",
        [require("stub").PLUGIN_DIR .. "Windows/WindowHousingCatalog.lua|c|UpdateCatalogData"] =
            "another list of pieces; how many there are follows",
        [require("stub").PLUGIN_DIR .. "Windows/WindowHousingCatalog.lua|p|ApplyCurrentVariant"] =
            "another piece picked; its words and its tile's line follow",
        [require("stub").PLUGIN_DIR .. "Windows/WindowWardrobe.lua|w|SetTab"] =
            "retail's Appearances opens Items or Sets; the top row goes back to its places",
        [require("stub").PLUGIN_DIR .. "Windows/WindowWardrobe.lua|w|ClickTab"] =
            "retail's Appearances sizes its two tabs again after a click; the top row goes back to its places",
        [require("stub").PLUGIN_DIR .. "Windows/WindowWardrobe.lua|items|UpdateItems"] =
            "retail's page of looks as the game has just filled it; its cards follow",
        [require("stub").PLUGIN_DIR .. "Windows/WindowWardrobe.lua|items|SetActiveCategory"] =
            "another slot picked in retail's Appearances; its icon and name follow",
        [require("stub").PLUGIN_DIR .. "Windows/WindowWardrobe.lua|items|UpdateSlotButtons"] =
            "the game hangs its slots again for your shoulders; they go back to their places",
        [require("stub").PLUGIN_DIR .. "Windows/WindowWardrobe.lua|sets|SetItemFrameQuality"] =
            "a piece of the picked set as the game has just filled it; its rim follows",
        [require("stub").PLUGIN_DIR .. "Windows/WindowWardrobe.lua|sets|DisplaySet"] =
            "another set picked; its pieces go in a row",
        [require("stub").PLUGIN_DIR .. "Windows/WindowCollections.lua|b.name|SetText"] =
            "a toy's name, the last of what the game fills its button with; its card follows",
        -- The info panel's holder and the game's map (Daylight.Minimap.OnFade): their opacity is only read, for the
        -- minimap's strip and border. Daylight UI follows its holder the same way (Panel.lua 1206), and changes the
        -- map's alone for the AFK screen and the NPC scene.
        [require("stub").PLUGIN_DIR .. "Daylight.lua|h|SetAlpha"] = "SetAlpha on Daylight UI's info panel holder; the strip fades with it",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|mm|SetAlpha"] = "SetAlpha on the game's minimap; its border fades with it",
        [require("stub").PLUGIN_DIR .. "InfoBars/RepBar.lua|r|SetAlpha"] =
            "Daylight UI's reputation bar kept unseen under PenUltimate UI's while its own fade writes its opacity",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|holder|SetAlpha"] =
            "Daylight UI's quest list holder: its opacity is only read, for the joined window's box (Column.Follow)",
        -- Daylight UI's quest list holder (Minimap.lua hookQuests): its mover sets the list's
        -- scale there, which changes the list's units, so the held width is measured again.
        [require("stub").PLUGIN_DIR .. "Tooltips/Tooltips.lua|s:GetParent()|SetScale"] =
            "Tooltips.lua followScale: Daylight UI scales a tooltip card after its layout, with no paint after it. Runs after, once a shell, only redraws PenUltimate UI's ring",
        [require("stub").PLUGIN_DIR .. "Minimap/Minimap.lua|holder|SetScale"] =
            "Daylight UI's quest list holder; fits the held list width again after its scale changes (p1-minimap quest list match)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|W|Glow"] =
            "Daylight UI's own Widgets table, not a game object: a button's glow starting or stopping is noted (button-motion)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|w|Close"] =
            "Daylight UI's own Widgets table: each close button it makes gets an X that eases (button-motion)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|T|Show"] =
            "Daylight UI's own CombatText table, not a frame: the line of a spell the game calls out gets the ready ability's burst (CT.OnCast)",
        [require("stub").PLUGIN_DIR .. "Daylight.lua|w|DressClose"] =
            "Daylight UI's own Widgets table: each close button it dresses gets PenUltimate UI's close X (button-motion)",
        [require("stub").PLUGIN_DIR .. "InfoBars/RepBar.lua|r|SetAlpha"] =
            "a piece of Daylight UI's reputation bar: it stays out of sight while PenUltimate UI's stands in its place (comic-windows)",
        -- A weapon imbue on Daylight UI's own buff bar: a plain, unprotected button with no aura, which writes its time and stacks
        -- itself. The post-hooks put the tag's text color back and show the stack plate, and do nothing once the look is off.
        [require("stub").PLUGIN_DIR .. "Buffs/Buffs.lua|btn|SetTimeLeft"] = "Daylight UI's weapon button colors its time at each write",
        [require("stub").PLUGIN_DIR .. "Buffs/Buffs.lua|btn|SetCount"] = "Daylight UI's weapon button says its stacks only there",
        [require("stub").PLUGIN_DIR .. "Windows/ButtonMotion.lua|x|SetVertexColor"] =
            "the X of a Daylight UI close button, hidden under PenUltimate UI's: the color it is given says whether the pointer is on it (button-motion)",
        [require("stub").PLUGIN_DIR .. "Windows/ButtonMotion.lua|x|SetAlpha"] =
            "the X of a Daylight UI close button, hidden under PenUltimate UI's: the opacity it is given says whether it is pressed (button-motion)",
    },
    setscript = setscript,
    -- Size reads the client may refuse on purpose (a frame sized from a restricted
    -- container); Daylight UI's own LayoutShell reads them the same way.
    -- Geometry.SizePx reads GetWidth and GetHeight under pcall (a frame sized from a
    -- restricted container refuses the read) and returns nil on a refusal.
    -- Daylight.UnitIcons.Marked hands a secret raid marker index to SetSpriteSheetCell: the client raises when the unit
    -- has no marker, and that refusal is the answer. Its redraw notes read a frame's size as Daylight UI's slantMeasure does.
    -- Its spread redraw asks which parts are hidden, to draw those on screen first.
    pcalls = { [require("stub").PLUGIN_DIR .. "Look/Geometry.lua"] = 2, [require("stub").PLUGIN_DIR .. "Daylight.lua"] = 3 },
    itemTips = {},
    rules = {},
    media = {},
}
