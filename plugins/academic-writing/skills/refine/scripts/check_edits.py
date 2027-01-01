#!/usr/bin/env python3
# /// script
# requires-python = ">=3.9"
# ///
"""Report what the edits since the last commit touched in a manuscript.

  check_edits.py MANUSCRIPT

One line per finding:
  CHANGED  a changed or deleted passage, with its line and its beat
  SPACE    an invisible or doubled space on a changed line (an editor adds them; a source may need them)
Exit codes: 0 the report ran, 2 it could not run.
"""
import argparse, re, subprocess, sys, unicodedata
from pathlib import Path

INVISIBLE = re.compile(r"[\u00a0\u00ad\u2000-\u200d\u202f\u205f\u2060\u3000\ufeff]")
MARKER = re.compile(r"^<!-- (.*?beat \d+[a-z]?)")


def beat_at(lines, number):
    """The beat that holds this line: the last marker at or above it."""
    for line in reversed(lines[:max(number, 1)]):
        m = MARKER.match(line)
        if m:
            return m.group(1)
    return "before the first beat"


def main(argv=None):
    for stream in (sys.stdout, sys.stderr):  # Windows would use its own encoding for a pipe
        stream.reconfigure(encoding="utf-8")
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("manuscript")
    a = p.parse_args(argv)
    path = Path(a.manuscript)
    if not path.is_file():
        print(f"check_edits: no file {path}", file=sys.stderr)
        return 2
    git = ["git", "-C", str(path.resolve().parent)]
    tracked = subprocess.run(git + ["ls-files", "--error-unmatch", path.name], capture_output=True, text=True)
    diff = subprocess.run(git + ["diff", "--no-color", "--no-ext-diff", "-U0", "HEAD", "--", path.name],
                          capture_output=True, text=True, encoding="utf-8")
    if tracked.returncode or diff.returncode:
        print(f"check_edits: {path} is not committed in git, so its edits cannot be told apart", file=sys.stderr)
        return 2
    lines = path.read_text(encoding="utf-8").split("\n")
    out = []
    for start, count in re.findall(r"^@@ -\S+ \+(\d+)(?:,(\d+))? @@", diff.stdout, flags=re.M):
        start, count = int(start), int(count or 1)
        span = f"deleted after line {start}" if not count else f"line {start}" if count == 1 else f"lines {start}-{start + count - 1}"
        out.append(f"CHANGED\t{span}\t{beat_at(lines, start)}")
        for n in range(start, start + count):
            text = lines[n - 1]
            for m in INVISIBLE.finditer(text):
                name = unicodedata.name(m.group(), f"U+{ord(m.group()):04X}").lower()
                out.append(f"SPACE\tline {n}\t{name}: …{text[max(0, m.start() - 20):m.end() + 20]}…")
            for m in re.finditer(r"(?<=\S)  +(?=\S)", text):
                if not text.lstrip().startswith("|"):
                    out.append(f"SPACE\tline {n}\tdouble space: …{text[max(0, m.start() - 20):m.end() + 20]}…")
    print("\n".join(out) or "no edits since the last commit")
    return 0


if __name__ == "__main__":
    sys.exit(main())
