# /// script
# requires-python = ">=3.10"
# dependencies = ["typst==0.15.2", "pypandoc-binary==1.17"]
# ///
"""Build a designed PDF from a Markdown manuscript.

    uv run --script build-pdf.py <manuscript.md> <references.bib> <output folder>

Writes <output folder>/preprint_YYYY-MM-DD.pdf with today's date; a second build on one
day replaces it. Stops, and leaves an earlier PDF alone, on a citation with no bib entry,
a figure that does not exist, or content that has no place in the design. uv brings pandoc and Typst in fixed versions, and the
fonts come from the skill, so the result is the same on every computer.
"""
import datetime
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import pypandoc
import typst

SKILL = Path(__file__).resolve().parent.parent
FILTERS_BEFORE = ["html.lua", "front.lua"]
FILTERS_AFTER = ["group-authors.lua", "mark-gaps.lua", "ties.lua", "links.lua", "layout.lua"]
REFERENCE_LINE = 10.4   # height of one line in the reference list, in pt
MAX_MOVES = 40          # how many paragraphs a figure may move up


def stop(message):
    sys.exit(f"build-pdf: {message}\nbuild-pdf: stopped, no file written")


def pandoc():
    """The pandoc that came with this script, also when another one is installed."""
    files = Path(pypandoc.__file__).parent / "files"
    return str(next(p for p in (files / "pandoc", files / "pandoc.exe") if p.is_file()))


def yaml_path(path):
    """A path as a YAML value. Pandoc reads it as Markdown, so "O'Neil" or "a--b" needs escapes."""
    return json.dumps(re.sub(r"([!-/:-@\[-`{-~])", r"\\\1", path.as_posix()), ensure_ascii=False)


def to_typst(manuscript, bib, work):
    """Run pandoc in the manuscript's folder, so that the figure paths hold."""
    defaults = work / "defaults.yaml"
    # Defaults only: a manuscript that sets one of these in its YAML header wins.
    defaults.write_text(
        "lang: en-GB\nstatus: Preprint · Not peer reviewed\nreference-section-title: References\n"
        f"link-citations: true\ncsl: {yaml_path(SKILL / 'assets/apa.csl')}\n", encoding="utf-8")
    out = work / "paper.typ"
    command = [pandoc(), str(manuscript), "--from", "markdown", "--to", "typst", "--wrap=none",
               "--template", str(SKILL / "assets/template.typ"), "--metadata-file", str(defaults)]
    command += [f"--lua-filter={SKILL / 'scripts' / name}" for name in FILTERS_BEFORE]
    command += ["--citeproc", "--bibliography", str(bib)]
    command += [f"--lua-filter={SKILL / 'scripts' / name}" for name in FILTERS_AFTER]
    run = subprocess.run(command + ["--output", str(out)], cwd=manuscript.parent, capture_output=True, text=True,
                         encoding="utf-8", env={**os.environ, "MD_TO_PDF_WORK": str(work)})
    if run.stderr.strip():
        print(run.stderr.strip(), file=sys.stderr)
    if run.returncode or re.search(r"citation .* not found", run.stderr):
        stop("see the messages above")
    return out.read_text(encoding="utf-8")


class Paper:
    """The Typst text of the paper, and where its parts land on the pages."""

    def __init__(self, text, work):
        self.text, self.work, self.inputs, self.moved = text, work, {}, {}

    def _options(self):
        (self.work / "paper.typ").write_text(self.text, encoding="utf-8")
        return dict(input=str(self.work / "paper.typ"), root=str(self.work), sys_inputs=self.inputs,
                    font_paths=[str(SKILL / "assets/fonts")], ignore_system_fonts=True)

    def records(self):
        """All records of article.typ: {kind: [fields, ...]}."""
        kinds = ["too-tall", "column-pos", "page-box", "main-end", "float-pos", "ref-pos", "refs-end"]
        found = json.loads(typst.query(selector="selector(" + ").or(".join(f"<{k}>" for k in kinds) + ")",
                                       **self._options()))
        out = {k: [] for k in kinds}
        for item in found:
            out[item["label"].strip("<>")].append(item["value"])
        if out["too-tall"]:
            stop("longer than one page:\n" + "\n".join(
                f"- {t['name']} ({'across both columns' if t['wide'] else 'in one column'}): {t['pages']:.1f} pages"
                for t in out["too-tall"]) + "\nThe author decides what to do; SKILL.md lists the choices.")
        return out

    def write(self, path):
        typst.compile(output=str(path), **self._options())


def keep_figures_in_the_text(paper):
    """Move a wide figure up, paragraph by paragraph, until it stands before the end matter."""
    for _ in range(20):
        found = paper.records()
        if not found["main-end"]:
            return
        last = found["main-end"][0]["page"]
        # A figure that comes after the mark in the manuscript, in an appendix, stays there.
        end = paper.text.index("#main-end")
        late = [f["id"] for f in found["float-pos"] if f["page"] > last and paper.text.index(f"// float {f['id']} begin\n") < end]
        if not late:
            return
        original = paper.text
        name = late[0]
        chunk = re.search(rf"// float {name} begin\n.*?\n// float {name} end\n", original, re.S)
        rest = original[:chunk.start()] + original[chunk.end():]
        slots = [m for m in re.finditer(r"// slot \d+\n", rest) if m.start() < chunk.start()]
        for slot in reversed(slots[-MAX_MOVES:]):
            paper.text = rest[:slot.start()] + chunk.group() + "\n" + rest[slot.start():]
            found = paper.records()
            place = {f["id"]: f["page"] for f in found["float-pos"]}
            if place[name] <= found["main-end"][0]["page"]:
                break
        else:
            paper.text = original
            print(f"warning: wide figure or table number {name} stands after the end of the text", file=sys.stderr)
            return


def keep_off_the_foot(paper):
    """Find what runs out of its column, over the foot of the page, and name it for article.typ."""
    for _ in range(20):
        found = paper.records()
        bottom = found["page-box"][0]["top"] + found["page-box"][0]["height"]
        over = [c for c in found["column-pos"] if c["y"] + c["height"] > bottom + 1]
        if not over:
            break
        paper.moved[over[0]["id"]] = over[0]   # one at a time: it can change the pages after it
        paper.inputs["overflows"] = ",".join(map(str, paper.moved))
    return bool(paper.moved)


def balance_last_page(paper):
    """Name the reference that opens the right-hand column of the last page."""
    found = paper.records()
    if not found["ref-pos"] or not found["refs-end"]:
        return
    box, end = found["page-box"][0], found["refs-end"][0]
    here = [r for r in found["ref-pos"] if r["page"] == end["page"]]
    # Never before the first reference: its heading would stay behind alone.
    left = [r for r in here if r["x"] < box["middle"] and r is not found["ref-pos"][0]]
    if not left:
        return
    right_height = end["y"] - box["top"] if end["x"] > box["middle"] else 0
    left_height = box["height"] if right_height else end["y"] - box["top"]
    if abs(left_height - right_height) <= 2 * REFERENCE_LINE:
        return
    target = box["top"] + (left_height + right_height) / 2
    best = min(left, key=lambda r: abs(r["y"] - target))
    if best["y"] > box["top"] + REFERENCE_LINE:
        paper.inputs["colbreak"] = best["key"]


def main():
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(encoding="utf-8")
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    manuscript, bib = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve()
    for file in (manuscript, bib):
        if not file.is_file():
            stop(f"no such file: {file}")
    folder = Path(sys.argv[3]).resolve()
    folder.mkdir(parents=True, exist_ok=True)
    out = folder / f"preprint_{datetime.date.today():%Y-%m-%d}.pdf"

    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        shutil.copy(SKILL / "assets/article.typ", work)
        shutil.copytree(SKILL / "assets/droplet", work / "droplet")
        paper = Paper(to_typst(manuscript, bib, work), work)
        try:
            keep_figures_in_the_text(paper)
            if keep_off_the_foot(paper):
                keep_figures_in_the_text(paper)
                keep_off_the_foot(paper)
            for item in paper.moved.values():
                print(f"note: {item['name']} is too tall for the rest of its page, so it "
                      + ("runs on in the next column" if item["is-table"] else "stands at the top of the next page"), file=sys.stderr)
            balance_last_page(paper)
            paper.write(work / "paper.pdf")
        except (typst.TypstError, RuntimeError) as error:  # a query raises RuntimeError
            stop(f"Typst: {error}")
        try:
            shutil.copyfile(work / "paper.pdf", out)
        except OSError:
            stop(f"cannot write {out}; is it open in another program?")
    print(f"built: {out}")


if __name__ == "__main__":
    main()
