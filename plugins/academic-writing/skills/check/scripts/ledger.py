#!/usr/bin/env python3
# /// script
# requires-python = ">=3.9"
# ///
"""Read and change the reference ledger one row at a time.

  ledger.py check LEDGER                         every fault in the ledger, one line each
  ledger.py show  LEDGER [--key K] [--beat B] [--open]
                                                 the matching rows, as JSON lines; --open gives only those
                                                 that are not settled (unchecked, incorrect, unverified)
  ledger.py add   LEDGER  < row.json             append one row (creates the ledger if it is missing)
  ledger.py set   LEDGER --key K --beat B [--has TEXT]  < fields.json
                                                 change these fields of the one matching row

`add` and `set` read a JSON object from stdin, so quotes and dollar signs need no escaping.
Untouched rows keep their exact bytes: line endings, quoting and order stay as they were.
`check` compares each `sentence` with its manuscript, ignoring line breaks and kinds of space.
Exit codes: 0 fine, 1 `check` found faults, 2 the command could not run (nothing was written).
"""
import argparse, csv, io, json, os, re, shutil, sys, tempfile
from pathlib import Path

COLUMNS = ["key", "file", "beat", "sentence", "quote", "where", "status", "date", "note"]
STATUSES = ["unchecked", "correct", "incorrect", "unverified", "ruled", "cut"]
BROKEN = "wrong number of fields, or several rows read as one (look for a stray \")"
SETTLED = ["correct", "ruled", "cut"]


class LedgerError(Exception):
    pass


def split_records(text):
    """Split CSV text into raw records; a line break inside quotes does not end a record.

    As in the csv module, a quote opens a quoted field only as the first character of the
    field. Inside a plain field (a 5" step) it is a character like any other.
    """
    records, start, quoted, i = [], 0, False, 0
    while i < len(text):
        c = text[i]
        if quoted:
            if c == '"' and text[i + 1:i + 2] == '"':
                i += 1
            elif c == '"':
                quoted = False
        elif c == '"' and (i == start or text[i - 1] == ","):
            quoted = True
        elif c in "\r\n":
            if text[i:i + 2] == "\r\n":
                i += 1
            records.append(text[start:i + 1])
            start = i + 1
        i += 1
    if quoted:
        raise LedgerError("a quote is opened and never closed")
    if start < len(text):
        records.append(text[start:])
    return records


def fields(raw):
    return next(csv.reader(io.StringIO(raw.rstrip("\r\n"), newline="")), [])


class Ledger:
    def __init__(self, path):
        self.path = Path(path)
        text = self.path.read_bytes().decode("utf-8")
        self.bom = text.startswith("\ufeff")
        self.raw = split_records(text.lstrip("\ufeff"))
        self.before = list(self.raw)
        if not self.raw:
            raise LedgerError(f"{path} is empty: it needs the header row")
        self.eol = "\r\n" if self.raw[0].endswith("\r\n") else "\n"
        self.header = fields(self.raw[0])
        missing = [c for c in COLUMNS if c not in self.header]
        if missing:
            raise LedgerError(f"missing columns: {', '.join(missing)}")

    def rows(self):
        """Yield (index into raw, line number, fields or None if the row is broken)."""
        line = 1
        for i, raw in enumerate(self.raw):
            if i and raw.strip():
                f = fields(raw)
                row = dict(zip(self.header, f)) if len(f) == len(self.header) else None
                # A stray quote at the start of a field can hide the rows below it in that field.
                name = row and re.escape(row["file"])
                if name and any(re.search(rf'[\r\n]"?[^,\r\n]*"?,"?{name}"?,', value) for value in f):
                    row = None
                yield i, line, row
            line += raw.count("\n") or raw.count("\r")

    def encode(self, row, like=None):
        quoting = csv.QUOTE_ALL if like and re.match(r'^"[^"]*","', like) else csv.QUOTE_MINIMAL
        out = io.StringIO(newline="")
        csv.writer(out, quoting=quoting, lineterminator=self.eol).writerow([row.get(c, "") for c in self.header])
        return out.getvalue()

    def refuse_if_broken(self):
        bad = [str(line) for _, line, row in self.rows() if row is None]
        if bad:
            raise LedgerError(f"{BROKEN} on line {', '.join(bad)}; repair that first")

    def write(self, changed):
        """Save, but only if row number `changed` is the one difference to the file that was read."""
        text = "".join(self.raw)
        kept = [r.rstrip("\r\n") for i, r in enumerate(self.raw) if i != changed]
        if split_records(text) != self.raw or kept != [r.rstrip("\r\n") for i, r in enumerate(self.before) if i != changed]:
            raise LedgerError("this would change other rows too; nothing was saved")
        text = ("\ufeff" if self.bom else "") + text
        fd, tmp = tempfile.mkstemp(dir=self.path.parent, prefix=".ledger-")
        try:
            with os.fdopen(fd, "wb") as f:
                f.write(text.encode("utf-8"))
            if self.path.exists():
                shutil.copymode(self.path, tmp)
            else:
                os.chmod(tmp, 0o644)
            os.replace(tmp, self.path)
        except BaseException:
            os.path.exists(tmp) and os.unlink(tmp)
            raise


def validate(row, header):
    unknown = [k for k in row if k not in header]
    if unknown:
        raise LedgerError(f"unknown fields: {', '.join(unknown)}")
    if not all(isinstance(v, str) for v in row.values()):
        raise LedgerError("every field must be a string")
    for name in ("key", "file", "beat", "sentence"):
        if not row.get(name, "").strip():
            raise LedgerError(f"'{name}' is empty")
    if row.get("status") not in STATUSES:
        raise LedgerError(f"status '{row.get('status')}' is not one of {', '.join(STATUSES)}")
    if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", row.get("date", "")):
        raise LedgerError(f"date '{row.get('date')}' is not YYYY-MM-DD")


def flat(text):
    """Collapse every run of white space, no-break spaces included, to one space."""
    return re.sub(r"[\s\u200b\ufeff]+", " ", text).strip()


def manuscript(name, ledger_path, cache={}):
    """The manuscript's rendered text, or None if the file is not found."""
    if name not in cache:
        folder = Path(ledger_path).resolve().parent
        found = next((p for p in (Path(name), folder / name, folder.parent / name) if p.is_file()), None)
        cache[name] = found and flat(re.sub(r"<!--.*?-->", " ", found.read_text(encoding="utf-8"), flags=re.S))
    return cache[name]


def faults(ledger):
    for _, line, row in ledger.rows():
        if row is None:
            yield f"line {line}: {BROKEN}"
            continue
        label = f"line {line}: {row['key']}, {row['beat']}"
        try:
            validate(row, ledger.header)
        except LedgerError as e:
            yield f"{label}: {e}"
        if row["status"] == "cut":
            continue
        text = manuscript(row["file"], ledger.path)
        if text is None:
            yield f"{label}: manuscript '{row['file']}' not found"
        elif flat(row["sentence"]) not in text:
            yield f"{label}: sentence is not in the manuscript: {row['sentence']}"


def same_beat(a, b):
    """ "results beat 1", as in the marker, and "Results 1" are the same beat."""
    a, b = (re.sub(r"\s+(beat\s+)?(?=\d+[a-z]?$)", " ", flat(x).lower()) for x in (a, b))
    return a == b


def select(ledger, key=None, beat=None, has=None):
    return [(i, line, row) for i, line, row in ledger.rows() if row
            and key in (None, row["key"]) and (beat is None or same_beat(beat, row["beat"])) and (has is None or has in row["sentence"])]


def stdin_object():
    try:
        data = json.load(sys.stdin)
    except ValueError as e:  # also text that is not UTF-8
        raise LedgerError(f"stdin is not JSON: {e}")
    if not isinstance(data, dict):
        raise LedgerError("stdin must hold one JSON object")
    return data


def main(argv=None):
    # Windows would use its own encoding for a pipe, and turn "é" into "Ã©".
    sys.stdin.reconfigure(encoding="utf-8-sig")
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(encoding="utf-8")
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("command", choices=["check", "show", "add", "set"])
    p.add_argument("ledger")
    p.add_argument("--key")
    p.add_argument("--beat")
    p.add_argument("--has", help="text that the row's sentence contains")
    p.add_argument("--open", action="store_true", help="with show: only the rows that are not settled")
    a = p.parse_args(argv)
    try:
        if a.command == "add" and not Path(a.ledger).exists():
            Path(a.ledger).parent.mkdir(parents=True, exist_ok=True)
            row = stdin_object()
            validate(row, COLUMNS)
            new = Ledger.__new__(Ledger)
            new.path, new.bom, new.eol, new.header = Path(a.ledger), False, "\n", COLUMNS
            new.raw = [",".join(COLUMNS) + "\n", new.encode(row)]
            new.before = new.raw[:1]
            new.write(changed=1)
            print(f"created {a.ledger} with 1 row")
            return 0
        ledger = Ledger(a.ledger)
        if a.command == "check":
            found = list(faults(ledger))
            print("\n".join(found) or "ledger: no faults")
            return 1 if found else 0
        if a.command == "show":
            for _, line, row in select(ledger, a.key, a.beat, a.has):
                if a.open and row["status"] in SETTLED:
                    continue
                print(json.dumps({"line": line, **row}, ensure_ascii=False))
            return 0
        ledger.refuse_if_broken()
        if a.command == "add":
            row = stdin_object()
            validate(row, ledger.header)
            if not ledger.raw[-1].endswith(("\n", "\r")):
                ledger.raw[-1] += ledger.eol
            ledger.raw.append(ledger.encode(row, ledger.raw[1] if len(ledger.raw) > 1 else None))
            i, done = len(ledger.raw) - 1, f"added {row['key']}, {row['beat']}"
        else:
            if not a.key or not a.beat:
                raise LedgerError("set needs --key and --beat")
            hits = select(ledger, a.key, a.beat, a.has)
            if len(hits) != 1:
                lines = "".join(f"\n  line {line}: {row['sentence']}" for _, line, row in hits)
                raise LedgerError(f"{len(hits)} rows match; the selector must match one (narrow it with --has){lines}")
            i, line, row = hits[0]
            row.update(stdin_object())
            validate(row, ledger.header)
            ending = "" if not ledger.raw[i].endswith(("\n", "\r")) else ledger.eol
            ledger.raw[i] = ledger.encode(row, ledger.raw[i]).rstrip("\r\n") + ending
            done = f"changed line {line}: {row['key']}, {row['beat']}"
        ledger.write(changed=i)
        print(done)
        return 0
    except (LedgerError, OSError, UnicodeDecodeError) as e:
        print(f"ledger: {e}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
