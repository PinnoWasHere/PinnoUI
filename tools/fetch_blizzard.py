"""Download the game's own UI code the tests run, into tests/blizzard/.

    python tools/fetch_blizzard.py
    python tools/fetch_blizzard.py --game retail    # retail's, into tests/blizzard_retail/

The fake game the tests use is Daylight UI's, and so is the list of the game's
files it needs and the pinned commit of Gethe/wow-ui-source they come from. This
script runs Daylight UI's own fetch script from the checkout the tests load
(DUI_ROOT, else .daylight/DaylightUI, else the owner's worktree; see
tests/pu_harness.lua) and points its output here. Blizzard's code is never
committed (.gitignore).
"""
import importlib.util
import os
import sys
import time
from urllib import error as urlerror
from urllib import request as urlrequest

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
TESTS = os.path.join(ROOT, "tests")


def daylight_root():
    """The Daylight UI checkout, found the way tests/pu_harness.lua finds it."""
    env = os.environ.get("DUI_ROOT")
    candidates = [env] if env else [
        os.path.join(ROOT, ".daylight", "DaylightUI"),
        os.path.join(ROOT, "..", "..", "DaylightUI-worktrees", "pinlineui-pin-3.5.2", "DaylightUI"),
    ]
    for path in candidates:
        if path and os.path.isfile(os.path.join(path, "DaylightUI.toc")):
            return os.path.abspath(path)
    sys.exit("Daylight UI not found: clone it at the tag in tests/pin.lua into .daylight/DaylightUI, "
             "or set DUI_ROOT (see CONTRIBUTING.md).")


def get(url):
    req = urlrequest.Request(url, headers={"User-Agent": "wow-addon-tests"})
    for wait in (5, 15, 45, 90, None):
        try:
            with urlrequest.urlopen(req, timeout=90) as resp:
                return resp.read()
        except urlerror.HTTPError as e:
            # 429: GitHub asks for fewer requests for a while.
            if e.code != 429 or wait is None:
                raise
            time.sleep(wait)


def main():
    if "--cdm" in sys.argv:
        sys.exit("--cdm rewrites Daylight UI's own catalogue; run it in Daylight UI's repo, not here.")
    script = os.path.join(daylight_root(), "tools", "fetch_blizzard.py")
    spec = importlib.util.spec_from_file_location("daylight_fetch_blizzard", script)
    fetch = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(fetch)
    fetch.TESTS = TESTS
    fetch.OUT = os.path.join(TESTS, "blizzard")
    fetch.get = get
    fetch.main()


if __name__ == "__main__":
    main()
