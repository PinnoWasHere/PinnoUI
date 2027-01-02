"""Run the tests for the files you changed: a quick selection while you work.

From the repo root:
    python tools/affected.py                         your uncommitted changes (needs git)
    python tools/affected.py --since main            changed since a commit, plus uncommitted
    python tools/affected.py --files PenUltimateUI.lua  these files only
    python tools/affected.py --list ...              say which tests and why, run nothing
    python tools/affected.py --all                   the whole suite
    python tools/affected.py --quick ...             any of these without the sweeps

The selection is quick feedback, not coverage. It comes from the tests themselves, as
Daylight UI's does: a changed file runs the tests that name it, the tests that use its
namespace (ns.Meter for Meter.lua), and the tests named after it (test_meter*), with the
checks that read every shipped file. Nothing is registered anywhere: a new test is picked up
by its name and by what it mentions. Every test loads the whole plugin, so only the whole
suite proves a change. GitHub runs it for each release, and nobody runs it on a PC. A change to
a file others are built on is said, so the release's run is known to matter for it.

PenUltimate UI runs on WoW: Forever and on retail. Every shipped change logs in on both (test_load_retail).
A fight, the settings window and an update from the last release are played on both for a change to
the files each covers (COVERS). The tests you changed run a second time as retail (PENULTIMATEUI_GAME=retail), and so do the tests
of a file that asks which game it is.

A shipped file no test names, and shipped code changed with no test beside it, are said at the end.

The sweeps (tests/Sweeps/ and tests/Parity/) try every setting and are slow. --quick leaves
them out, except one you changed yourself.

A mistyped option, a base git cannot read, a path that names nothing, and a run in which not
every selected test file ran all end with an error, never with success.
"""
import os
import re
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))

# Read every shipped file: a few seconds together, so any shipped change runs them.
EVERY_SHIPPED = ["test_load", "test_load_retail", "test_hygiene", "test_guards", "test_lag"]
# The steps played on both games, by the files each covers. A setting or a place is given by a file that has DEFAULTS or Movers.
# test_first_login_shapes finds a piece off the screen or over another: a file that places a piece, or that others take sizes from.
COVERS = {
    "test_fight_retail": lambda f, text: re.match(r"(UnitFrames|Nameplates|Buffs|ActionBars|Popups|InfoBars|Meter)/|Daylight\.lua$|PenUltimateUI\.lua$", f),
    "test_settings_retail": lambda f, text: re.match(r"Settings/|(Daylight|PenUltimateUI|Options|Preset)\.lua$", f),
    "test_first_login_shapes": lambda f, text: re.match(r"UnitFrames/|Look/(?!Media)|(Preset|Daylight|PenUltimateUI)\.lua$", f)
        or re.search(r"\bDEFAULTS\b|\bMovers\b", text),
    "test_release_moves": lambda f, text: f in ("Preset.lua", "Settings/Former.lua") or re.search(r"\bDEFAULTS\b|\bMovers\b", text),
}
# Code that differs between the two games.
ASKS_GAME = re.compile(r"\bRetail\(\)")
RETAIL_MOST = 40
# The .toc decides what loads and what ships.
TOC_TESTS = ["test_load", "test_hygiene", "test_guards"]
# Files most others are built on: the whole suite is owed before a pull request.
SHARED = {"PenUltimateUI.lua", "Look/Media.lua", "Look/Style.lua", "Look/Geometry.lua", "Daylight.lua", "Look/Construct.lua", "Look/Render.lua",
          "Look/Panel.lua", "Look/Layout.lua", "Settings/Shell.lua", "Settings/Controls.lua", "Settings/Workspace.lua", "Options.lua",
          # Threat is built on the meter's weights, text colors and row styles.
          "Meter/Meter.lua", "Settings/WorkspaceMeter.lua"}
# A family of files that share their tests. The drag shards (test_lag_drag_*) are found by
# name, so a new shard is never left out.
DRAG_SHARD = "test_lag_drag_"
FAMILIES = [
    (re.compile(r"^(Player|WorkspacePlayer)"),
     ["test_player", "test_player_appearance", "test_player_apply", "test_player_apply_steps", "test_player_v2",
      "test_player_first_use", "test_player_timing", "test_player_swing", "test_workspace_player", "test_native_probes"],
     True),
    (re.compile(r"^(Meter|Threat|WorkspaceMeter|WorkspaceThreat)"),
     ["test_meter", "test_threat", "test_threat_fixture"], False),
    (re.compile(r"^(Junction|Styles|Compose)$"), ["test_junction", "test_junction_lab"], False),
    (re.compile(r"^(Workspace|Controls)"), [], True),
]
# The harness itself: the load test proves it still loads Daylight UI and the plugin.
HARNESS = {"tests/pu_harness.lua", "tests/run.lua", "tests/pin.lua", "tests/files.lua"}
IGNORED = (".github/", ".daylight/", "tests/blizzard/")
DOCUMENT = (".md", ".csv", ".json", ".yaml", ".yml", ".txt")
# The folders of the sweeps, as tests/run.lua has them.
SWEEPS = ("Sweeps", "Parity")
OPTIONS = {"--list": 0, "--all": 0, "--quick": 0, "--since": 1, "--files": None}


class SelectionError(Exception):
    """The selection cannot be trusted: a mistyped option, a failed git call, a base git does
    not know, a path that names nothing."""


def run_git(*args, root=None):
    """git's output, or SelectionError: an empty answer after a failure would read as no change."""
    try:
        res = subprocess.run(["git", *args], cwd=root or ROOT, capture_output=True, text=True, encoding="utf-8",
                             errors="replace")
    except OSError as e:
        raise SelectionError("git did not run: %s" % e)
    if res.returncode != 0:
        why = res.stderr.strip().splitlines()
        raise SelectionError("git %s failed: %s" % (" ".join(args[:2]), why[-1] if why else "exit %d" % res.returncode))
    return res.stdout


def check_base(since, root=None):
    """SelectionError unless since names one commit. git's own check also accepts ^HEAD (every
    commit but HEAD), which names none: the answer must be a plain commit id."""
    try:
        found = run_git("rev-parse", "--verify", "--quiet", since + "^{commit}", root=root).strip()
    except SelectionError:
        found = ""
    if since.startswith(("^", "-")) or not re.fullmatch(r"[0-9a-f]{40,64}", found):
        raise SelectionError("--since %s is not a commit git knows" % since)


def changed(since=None, root=None):
    """Paths changed since a commit (default HEAD) plus untracked ones. NUL-delimited, so a path
    with a space is one path; without rename detection, so a renamed file's old path is listed
    too."""
    if since:
        check_base(since, root)
    # --relative: paths as seen from the folder git runs in, as ls-files gives them, so the
    # tool works in a repository of its own and in a folder of a larger one.
    names = set(run_git("diff", "--name-only", "--no-renames", "--relative", "-z", since or "HEAD",
                        root=root).split("\0"))
    names |= set(run_git("ls-files", "--others", "--exclude-standard", "-z", root=root).split("\0"))
    return sorted(n for n in names if n)


def text_of(path):
    try:
        with open(path, encoding="utf-8", errors="replace") as handle:
            return handle.read()
    except OSError:
        return ""


def requires_of(text):
    return set(re.findall(r'require\("([\w_]+)"\)', text))


def lua_files(top):
    """(folder inside top, file name) for every Lua file under a tests folder, the game's code left out."""
    for at, subs, names in os.walk(top):
        folder = os.path.relpath(at, top).replace("\\", "/")
        subs[:] = sorted(s for s in subs if s != "blizzard")
        for f in sorted(names, key=str.lower):
            if f.endswith(".lua"):
                yield "" if folder == "." else folder, f


def test_files(dirs):
    """name -> { text, requires, sweep } for every test file in the given tests folders.
    requires holds every helper a test reaches, through other helpers too."""
    found, helpers = {}, {}
    for d in dirs:
        for sub, f in lua_files(d):
            if sub in ("", "helpers") and not f.startswith("test_"):
                helpers[f[:-4]] = requires_of(text_of(os.path.join(d, sub, f)))
    for at, d in enumerate(dirs):
        for sub, f in lua_files(d):
            prefix = "repro/" if sub == "repro" else ""
            if not prefix and not f.startswith("test_"):
                continue
            text = text_of(os.path.join(d, sub, f))
            reach, todo = set(), list(requires_of(text))
            while todo:
                m = todo.pop()
                if m not in reach:
                    reach.add(m)
                    todo.extend(helpers.get(m, ()))
            found[prefix + f[:-4]] = {"text": text, "requires": reach, "sweep": sub in SWEEPS,
                                        "addon": at == 0}
    return found


def shipped():
    """The Lua files the plugin's .toc lists."""
    files = set()
    for line in text_of(os.path.join(ROOT, "PenUltimateUI.toc")).splitlines():
        line = line.split(" [")[0].strip().replace("\\", "/")
        if line.endswith(".lua") and not line.startswith("#"):
            files.add(line)
    return files


def readers(path, tests):
    """The tests that name a file: by its path, its file name, or the folder it is in when
    that folder is deeper than one level."""
    base = os.path.basename(path)
    folder = os.path.dirname(path)
    out = [n for n, t in tests.items() if path in t["text"] or base in t["text"]]
    if "/" in folder:
        out += [n for n, t in tests.items() if folder + "/" in t["text"]]
    return out


def helper_users(stem, tests):
    """The tests that load a helper, or name it as a file or a quoted string. Its bare name is not
    enough: reads and drawn are everyday words."""
    called = re.compile(r"""["'/]%s(\.lua)?["']|\b%s\.lua\b""" % ((re.escape(stem),) * 2))
    return [n for n, t in tests.items() if stem in t["requires"] or called.search(t["text"])]


def users_of(f, tests):
    """The tests that are about a shipped Lua file, read from the tests themselves: the ones
    that name its path or file name, the ones that use its namespace (any x.Meter for
    Meter.lua), and the ones named after it (test_meter, test_meter_*)."""
    base = os.path.basename(f)
    stem = base[:-4]
    uses = re.compile(r"[\w)\]]\." + re.escape(stem) + r"\b")
    # MeterHover names test_meterhover and test_meter_hover alike.
    names = {"test_" + stem.lower(), "test_" + re.sub(r"(?<=[a-z0-9])(?=[A-Z])", "_", stem).lower()}
    out = []
    for n, t in tests.items():
        named = any(n == name or n.startswith(name + "_") for name in names)
        if f in t["text"] or base in t["text"] or uses.search(t["text"]) or named:
            out.append(n)
    return out


def pick(files, tests):
    """(tests -> why, files the whole suite is owed for) for paths relative to the repo root."""
    picked, wide = {}, []
    ship = shipped()

    def add(names, why):
        for n in names:
            if n in tests and n not in picked:
                picked[n] = why

    for f in files:
        base = os.path.basename(f)
        stem = base[:-4] if base.endswith(".lua") else base
        if f.startswith(IGNORED):
            continue
        if f.endswith(DOCUMENT):
            add(readers(f, tests), f)
        elif f in HARNESS or f.startswith("tools/"):
            add(["test_load"], f)
            wide.append(f)
        elif f.endswith(".toc"):
            add(TOC_TESTS, f)
            wide.append(f)
        elif f.startswith("tests/"):
            name = ("repro/" if f.startswith("tests/repro/") else "") + stem if f.endswith(".lua") else None
            if name in tests:
                # Itself, and the tests that load it by name (a wrapper around another test).
                add([name], f)
                add([n for n, t in tests.items() if stem in t["text"]], f + " (loaded by name)")
            else:
                users = helper_users(stem, tests)
                add(users, f)
                if not users or not f.startswith("tests/data/"):
                    wide.append(f)
        elif f.endswith(".lua"):
            add(EVERY_SHIPPED, "every shipped Lua change")
            text = text_of(os.path.join(ROOT, f))
            add([n for n, covers in COVERS.items() if covers(f, text)], f + " (what it covers: COVERS)")
            if f in SHARED or f not in ship:
                wide.append(f)
            for pattern, family, drags in FAMILIES:
                if pattern.match(stem):
                    add(family, f + " (its family's tests)")
                    if drags:
                        add([n for n in tests if n.startswith(DRAG_SHARD)], f + " (the drag sweeps)")
            add(users_of(f, tests), f)
        else:
            wide.append(f)
    return picked, wide


def on_retail(files, tests, root=None):
    """The addon's tests to run a second time as retail: each changed test, and the tests of each
    shipped file that asks which game it is. The sweeps are left to a full run, and so is a file
    others are built on (SHARED, or over RETAIL_MOST tests)."""
    ship, out = shipped(), set()
    for f in files:
        name = os.path.basename(f)[:-4]
        if f.startswith("tests/") and f.endswith(".lua") and name in tests:
            out.add(name)
        elif f in ship and f not in SHARED and ASKS_GAME.search(text_of(os.path.join(root or ROOT, f))):
            users = [n for n in users_of(f, tests) if not tests[n]["sweep"]]
            if len(users) <= RETAIL_MOST:
                out.update(users)
    return sorted(n for n in out if tests[n]["addon"])


def missing_tests(files, tests):
    """What to say about shipped code that changed without a test."""
    code = [f for f in files if f in shipped()]
    out = ["No test names %s: add one, or say in the commit which test covers it." % f
           for f in code if not users_of(f, tests)]
    if code and not any(f.startswith("tests/") for f in files):
        out.append("Shipped code changed and no test did. A change adds or updates its test in the same commit.")
    return out


def without_sweeps(files, picked, tests):
    """picked without the sweeps, but for one that is itself a changed file."""
    changed_names = {os.path.basename(f)[:-4] for f in files if f.endswith(".lua")}
    return {n: why for n, why in picked.items() if not tests[n]["sweep"] or n in changed_names}


def run_checked(cmd, expected, cwd, only_list, game=None):
    """Runs the runner and checks that every expected test file ran (None: any number). 0 only when all passed."""
    print("$ " + " ".join(cmd))
    if only_list:
        return 0
    sys.stdout.flush()
    env = dict(os.environ, PENULTIMATEUI_GAME=game) if game else None
    res = subprocess.Popen(cmd, cwd=cwd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf-8",
                           errors="replace")
    lines = []
    for line in res.stdout:
        lines.append(line)
        if "Waiting" in line:
            print(line, end="", flush=True)
    res.wait()
    out = "".join(lines).strip()
    print("\n".join(out.splitlines()[-30:]))
    # The runner's last lines say what ran: the files that returned a result, then the count.
    # A selection that did not all run is not a pass, whatever the exit code.
    counts = re.findall(r"(\d+) passed, (\d+) failed \((\d+) files", out)
    if not counts:
        print("FAIL: the runner printed no count, so nothing is known to have run.")
        return res.returncode or 3
    passed, failed, count = (int(n) for n in counts[-1])
    listed = re.findall(r"^ran:(.*)$", out, re.M)
    if not listed:
        print("FAIL: the runner did not list the test files that ran.")
        return res.returncode or 3
    ran = sorted(listed[-1].split())
    if expected is not None and ran != expected:
        missing = sorted(set(expected) - set(ran))
        print("FAIL: %d test file(s) selected, %d ran. No result from: %s."
              % (len(expected), len(ran), ", ".join(missing) or "(others ran instead)"))
        return res.returncode or 3
    if count == 0 or (expected is not None and count != len(expected)):
        print("FAIL: %s test file(s) selected, %d ran." % ("every" if expected is None else len(expected), count))
        return res.returncode or 3
    if failed > 0:
        print("FAIL: %d failed." % failed)
        return res.returncode or 1
    if passed == 0 and not (game and re.search(r"^\d+ tests skipped", out, re.M)):
        print("FAIL: the test files that ran registered no test.")
        return res.returncode or 3
    print("Ran %d test file(s): %s. %d tests passed, %d failed." % (count, ", ".join(ran), passed, failed))
    return res.returncode


def report_and_run(files, picked, wide, only_list, cwd, runner="tests/run.lua", every=None, run_all=False, quick=False,
                   retail=()):
    """Says what was selected and why, runs it, and checks that it ran. every lists the test
    files of the whole suite, retail the ones to run again as retail. 0 only when every selected
    test file ran and passed, or when nothing in the change needs a test."""
    if quick:
        print("The sweeps are left out (--quick): this does not prove a finished change.")
        picked = without_sweeps(files, picked, every)
        every = [n for n in every if not every[n]["sweep"]]
    if run_all:
        print("Every test file but the sweeps." if quick else "The whole suite.")
        cmd = ["luajit", runner, "--par"] + (["--quick"] if quick else [])
        expected = sorted(every) if every is not None else None
    elif picked:
        print("Quick selection, %d test file(s) for %d changed file(s):" % (len(picked), len(files)))
        for name in sorted(picked):
            print("  %-28s %s" % (name, picked[name]))
        cmd = ["luajit", runner, "--par", "--only"] + sorted(picked)
        expected = sorted(picked)
    else:
        cmd, expected = None, None
        print("No test is selected for these changes (%s)." % ", ".join(files[:6]))
    if wide and not run_all:
        print("Others are built on %s%s: the release's whole run on GitHub covers the rest."
              % (", ".join(wide[:6]), " ..." if len(wide) > 6 else ""))
    if cmd is None:
        return 0
    code = run_checked(cmd, expected, cwd, only_list)
    if retail:
        print("The same as retail, %d test file(s): PENULTIMATEUI_GAME=retail" % len(retail))
        code = run_checked(["luajit", runner, "--par", "--only"] + retail, retail, cwd, only_list, game="retail") or code
    return code


def relative(path, root):
    """The path from the repository root, with every . and .. folded away, so two spellings
    of one file are one path. A path that leaves the repository keeps its leading ../."""
    path = path.replace("\\", "/")
    if os.path.isabs(path):
        path = os.path.relpath(path, root).replace("\\", "/")
    return os.path.normpath(path).replace("\\", "/")


def parse(argv, root, options=None):
    """{ files or None, since, list, all, ... } from the arguments, or SelectionError for an
    option this tool does not have, an option given twice, or one without its value: a
    mistyped option must not read as nothing changed."""
    options = options or OPTIONS
    out = {"files": None, "since": None}
    seen, i = set(), 0
    while i < len(argv):
        arg = argv[i]
        if arg not in options:
            raise SelectionError("unknown option %s (known: %s)" % (arg, ", ".join(sorted(options))))
        if arg in seen:
            raise SelectionError("%s is given twice" % arg)
        seen.add(arg)
        takes = options[arg]
        if takes == 0:
            out[arg[2:]] = True
            i += 1
        elif takes == 1:
            if i + 1 >= len(argv) or argv[i + 1].startswith("--") or not argv[i + 1].strip():
                raise SelectionError("%s needs a value" % arg)
            out[arg[2:]] = argv[i + 1]
            i += 2
        else:
            j = i + 1
            while j < len(argv) and not argv[j].startswith("--"):
                j += 1
            values = [relative(a, root) for a in argv[i + 1:j]]
            if not values:
                raise SelectionError("%s names no file" % arg)
            out[arg[2:]] = values
            i = j
    for name, takes in options.items():
        if takes == 0:
            out.setdefault(name[2:], False)
    return out


def true_case(top, f):
    """A path as the disk spells it, folder by folder: on a disk that ignores case, a file git
    does not list would otherwise keep whatever case was typed."""
    at, parts = top, []
    for part in f.split("/"):
        try:
            match = [name for name in os.listdir(at) if name.lower() == part.lower()]
        except OSError:
            match = []
        part = part if part in match or not match else match[0]
        parts.append(part)
        at = os.path.join(at, part)
    return "/".join(parts)


def resolve(files, root=None):
    """The named files as git spells them. SelectionError for a path outside the repository and
    for one that is neither on disk nor known to git, now or in its history. A different upper
    or lower case is the same file on this disk, and is spelled as git tracks it."""
    top = root or ROOT
    listed = run_git("ls-files", "--cached", "--others", "--exclude-standard", "-z", root=root).split("\0")
    known = {n.lower(): n for n in listed if n}
    gone = None
    out = []
    for f in files:
        if f == ".." or f.startswith("../") or os.path.isabs(f):
            raise SelectionError("%s is outside the repository" % f)
        # Windows opens "name " and "name." as "name": such a spelling is a slip, not a file.
        if any(part != part.strip() or part.endswith(".") for part in f.split("/")):
            raise SelectionError("%r has a space or a dot at the end of a name" % f)
        if f.lower() in known:
            out.append(known[f.lower()])
        elif os.path.isdir(os.path.join(top, f)):
            raise SelectionError("%s is a folder: name the files in it" % f)
        elif os.path.isfile(os.path.join(top, f)):
            out.append(true_case(top, f))        # on disk and ignored by git
        else:
            if gone is None:
                # Deleted in the index, or deleted by a commit: both name a file that was here.
                gone = set(run_git("diff", "--name-only", "--no-renames", "--diff-filter=D", "-z", "HEAD",
                                   root=root).split("\0"))
                gone |= set(run_git("log", "--all", "--pretty=format:", "--name-only", "--diff-filter=D", "-z",
                                    root=root).replace("\n", "\0").split("\0"))
            if f not in gone:
                raise SelectionError("%s is not a file here, now or in git's history" % f)
            out.append(f)
    return out


def main(argv):
    try:
        args = parse(argv, ROOT)
        if args["since"]:
            check_base(args["since"])
        files = changed(args["since"]) if args["files"] is None else resolve(args["files"])
    except SelectionError as e:
        print("FAIL: %s" % e)
        return 2
    tests = test_files([os.path.join(ROOT, "tests")])
    if not files and not args["all"]:
        print("Nothing changed.")
        return 0
    picked, wide = pick(files, tests)
    code = report_and_run(files, picked, wide, args["list"], ROOT, every=tests, run_all=args["all"],
                          quick=args["quick"], retail=on_retail(files, tests))
    for line in missing_tests(files, tests):
        print(line)
    return code


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
