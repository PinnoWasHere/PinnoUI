# Contributing to PenUltimate UI

PenUltimate UI is a Daylight UI plugin for WoW: Forever and retail. It gives Daylight UI's frames a look
of its own. This page covers setup, the tests, the
rules a change must follow, and how to send it.

## Setup

1. Fork this repository and clone your fork into a folder named `PinnoUI`,
   the name the code has until the next version. Put it somewhere outside the game
   folder. The game's launcher can't update while an editor holds files open inside it.
2. Link the clone into the game. On Windows, in PowerShell:

   ```
   New-Item -ItemType Junction -Path "<game>\_forever_\Interface\AddOns\PinnoUI" -Target "<your clone>"
   ```

3. Install Daylight UI in the game as usual. PenUltimate UI needs it.
4. In the game, `/reload` loads your changes, new files included.

## Tests

The tests run PenUltimate UI on top of Daylight UI in a fake copy of the game, with no
WoW running. You need [LuaJIT](https://luajit.org), Python 3 and git. On Ubuntu, build
LuaJIT from source: the packaged one adds Lua 5.2 behavior, and a few tests fail on it.

The fake game is Daylight UI's own test harness. It is not kept in this repository, so
the tests load it from a Daylight UI checkout at the
release named in `tests/pin.lua`. Set it up once:

```
git clone --depth 1 --branch v3.5.2 https://github.com/dayightt/DaylightUI .daylight/DaylightUI
python tools/fetch_blizzard.py
python tools/fetch_blizzard.py --game retail
```

The first line puts the checkout where the tests look for it (`.daylight/` is ignored
by git). To keep it elsewhere, set `DUI_ROOT` to its folder. The second line downloads
the game's own UI code the fake game runs into `tests/blizzard/` (also ignored), and the third
retail's, into `tests/blizzard_retail/`. Use the
tag in `tests/pin.lua`; when the pin moves, check out the new tag and fetch again.

Then, while you work:

```
python tools/affected.py --files PinnoUI.lua    # the tests for the files you changed
python tools/affected.py --quick --files PinnoUI.lua    # the same without the slow sweeps
luajit tests/run.lua --par                              # everything, before you open the pull request
```

The whole suite takes about 20 minutes on a fast 32-thread PC and much longer on a small
one. Set `PINNOUI_FILE_BUDGET=180` for it, because the slowest files go over the usual
60 CPU seconds. Every pull request runs the whole suite on GitHub for both games, in 20 jobs that take equally long
(`.github/workflows/test.yml`).

If you fix a bug, first write a test that fails because of it, then fix the code until
the test passes. If the fake game behaves differently from the real client, the fix
goes in the fake game's fitting in `tests/pu_harness.lua`, with a note on what the
client does.

## Rules

- **WoW: Forever and retail.** Interface 16001, classic content on the modern client, and
  120107. Code written for the old Classic clients often doesn't work here.
- **Secret values.** In combat and in restricted content, many API returns are secret.
  You may pass one to a setter, but you can't compare it, do math on it, test it in an
  `if`, or use it as a table key. Check what a game function returns before using it.
- **Combat lockdown and restrictions.** Protected frames can't be shown, moved or
  resized in combat. Wait until the fight or restriction ends before such a change.
- **Never hook the game's frames.** No `hooksecurefunc` on a game object's method: in
  this client it breaks the game's own protected calls. React to events, or to Daylight
  UI's API, instead. `tests/Core/test_guards.lua` catches most of these.
- **One look, one builder.** PenUltimate UI has a look of its own, and Daylight UI supplies the
  function behind it. Every visible piece goes through the one builder for its treatment.
  Only `Render.lua` creates and colors textures and sets fonts, only `Style.lua` holds
  colors and names a typeface (text roles in `Style.TYPE`), and only `Media.lua` names media
  files. Do not add a second
  builder for a treatment that has one. Use Daylight UI through the calls in its `API.md`,
  and never copy its code, art or text. `tests/Core/test_look.lua` and `tests/Core/test_hygiene.lua`
  catch most breaks.
- **Per-frame work stays small.** Nothing runs every frame while idle unless
  `tests/Core/test_lag.lua` lists it with a reason and a budget.
- **US spelling** in code, comments and these docs (color, gray). The hygiene test
  checks it.

## Pull requests

- One change per pull request, kept small. Say what changes for the player and why.
- Don't change the version, the `.toc`'s metadata or `CHANGELOG.md`; that happens at
  release.
- For a bug report, open an issue with what you did, what you expected, and the error
  text.

## License

PenUltimate UI is source-available, not open source. Read `LICENSE` before you start.
You may fork this repository to prepare pull requests to it; you may not republish
PenUltimate UI or reuse its code, art or text elsewhere. `AGENTS.md` asks automated tools not
to copy or train on this code, and applies to any tool you work with here.

By opening a pull request, you confirm the work is yours to give, and you give the author the
license named under "Contributions" in `LICENSE`. Art made with an image generator, or taken from
anywhere else, must say so in the pull request.

Daylight UI's code stays in Daylight UI's repository. Don't copy any of it into this
one, tests included: the tests load it from your checkout.
