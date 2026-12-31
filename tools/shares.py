"""Shares the test files out between GitHub's jobs by how long each takes, so no job is left waiting for one.

    python3 tools/shares.py --part 0 --of 10 --game retail       the files of one job, a name a line, slowest first
    python3 tools/shares.py --plan --of 10                       how long each job should take
    python3 tools/shares.py --learn <folder>                     new times, from the times-* files of a finished run

tests/times.txt holds the CPU seconds each file took on GitHub: name, Forever, retail. Every job saves its own as an
artifact (.github/workflows/test.yml). To renew them: gh run download <run> -p "times-*" -D <folder>, then --learn.
A file with no time counts as an average one, so a new test needs nothing here. The times only decide which job runs a
file: each file is in exactly one job whatever they say.
"""
import argparse
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
GAMES = ("forever", "retail")


def test_names(tests):
    """Every test file's name, wherever it is under tests."""
    out = set()
    for at, _, names in os.walk(tests):
        out.update(n[:-4] for n in names if n.startswith("test_") and n.endswith(".lua"))
    return sorted(out)


def read_times(path):
    """name -> { game: seconds }"""
    times = {}
    try:
        with open(path, encoding="utf-8") as handle:
            for line in handle:
                if line.strip() and not line.startswith("#"):
                    name, *seconds = line.split()
                    times[name] = {g: float(s) for g, s in zip(GAMES, seconds) if s != "-"}
    except FileNotFoundError:
        pass
    return times


def share(names, seconds, of):
    """The files of each of `of` jobs: the slowest file first, each to the job with the least so far."""
    known = [seconds[n] for n in names if n in seconds]
    usual = sum(known) / len(known) if known else 1.0
    jobs = [[0.0, []] for _ in range(of)]
    for name in sorted(names, key=lambda n: (-seconds.get(n, usual), n)):
        job = min(jobs, key=lambda j: j[0])
        job[0] += seconds.get(name, usual)
        job[1].append(name)
    return jobs


def learn(folder, times):
    """times with what the times-<game>-<part>.txt files under folder say (name, a tab, seconds)."""
    for at, _, names in os.walk(folder):
        for n in names:
            game = n.split("-")[1] if n.startswith("times-") and n.endswith(".txt") else None
            if game in GAMES:
                with open(os.path.join(at, n), encoding="utf-8") as handle:
                    for line in handle:
                        name, seconds = line.split("\t")
                        times.setdefault(name, {})[game] = float(seconds)
    return times


def write_times(path, times, names):
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write("# CPU seconds on GitHub: test file, Forever, retail. Written by tools/shares.py --learn.\n")
        for n in names:
            if n in times:
                handle.write(" ".join([n] + ["%.0f" % times[n][g] if g in times[n] else "-" for g in GAMES]) + "\n")


def main(argv):
    p = argparse.ArgumentParser()
    p.add_argument("--part", type=int)
    p.add_argument("--of", type=int, default=10)
    p.add_argument("--game", choices=GAMES, default="forever")
    p.add_argument("--plan", action="store_true")
    p.add_argument("--learn", metavar="FOLDER")
    a = p.parse_args(argv)
    tests, path = os.path.join(ROOT, "tests"), os.path.join(ROOT, "tests", "times.txt")
    names, times = test_names(tests), read_times(path)
    if a.learn:
        write_times(path, learn(a.learn, times), names)
        return 0
    if a.plan:
        for game in GAMES:
            jobs = share(names, {n: t[game] for n, t in times.items() if game in t}, a.of)
            print("%s: %s CPU seconds" % (game, ", ".join("%.0f" % s for s, _ in jobs)))
        return 0
    if a.part is None or not 0 <= a.part < a.of:
        p.error("--part is a job's number, from 0 to one under --of")
    print("\n".join(share(names, {n: t[a.game] for n, t in times.items() if a.game in t}, a.of)[a.part][1]))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
