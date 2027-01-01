# /// script
# requires-python = ">=3.10"
# dependencies = ["pypandoc-binary==1.17", "lxml"]
# ///
"""Build a Word draft from a Markdown manuscript.

    uv run --script build-docx.py <manuscript.md> <references.bib> <output folder> [<template.docx>]

Writes <output folder>/draft_YYYY-MM-DD.docx with today's date; a second build on one
day replaces it. Prints the length of the abstract and the main text, and the number of
figures and tables. Stops, and leaves an earlier draft alone, on a citation with no bib
entry or a figure that Word cannot show. uv brings pandoc in a fixed version, so the
result is the same on every computer. The template is assets/reference.docx by default.
"""
import datetime
import json
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

import pypandoc
from lxml import etree

SKILL = Path(__file__).resolve().parent.parent
FILTERS_BEFORE = ["html.lua"]
FILTERS_AFTER = ["group-authors.lua", "structure.lua", "counts.lua", "mark-gaps.lua"]
W = "{http://schemas.openxmlformats.org/wordprocessingml/2006/main}"


def stop(message):
    sys.exit(f"build-docx: {message}\nbuild-docx: stopped, no file written")


def pandoc():
    """The pandoc that came with this script, also when another one is installed."""
    files = Path(pypandoc.__file__).parent / "files"
    return str(next(p for p in (files / "pandoc", files / "pandoc.exe") if p.is_file()))


def yaml_path(path):
    """A path as a YAML value. Pandoc reads it as Markdown, so "O'Neil" or "a--b" needs escapes."""
    return json.dumps(re.sub(r"([!-/:-@\[-`{-~])", r"\\\1", path.as_posix()), ensure_ascii=False)


def to_word(manuscript, bib, template, work):
    """Run pandoc in the manuscript's folder, so that the figure paths hold."""
    defaults = work / "defaults.yaml"
    # Defaults only: a manuscript that sets one of these in its YAML header wins.
    defaults.write_text("lang: en-GB\nreference-section-title: References\n"
                        f"csl: {yaml_path(SKILL / 'assets/apa.csl')}\n", encoding="utf-8")
    out = work / "draft.docx"
    command = [pandoc(), str(manuscript), "--from", "markdown", "--metadata-file", str(defaults)]
    command += [f"--lua-filter={SKILL / 'scripts' / name}" for name in FILTERS_BEFORE]
    command += ["--citeproc", "--bibliography", str(bib)]
    command += [f"--lua-filter={SKILL / 'scripts' / name}" for name in FILTERS_AFTER]
    run = subprocess.run(command + ["--reference-doc", str(template), "--output", str(out)], cwd=manuscript.parent,
                         capture_output=True, text=True, encoding="utf-8")
    if run.stderr.strip():
        print(run.stderr.strip(), file=sys.stderr)
    if run.returncode or re.search(r"citation .* not found|Could not fetch|replacing image", run.stderr):
        stop("see the messages above")
    return out


def prune_styles(path):
    """Keep only the styles that the file uses, so that Word's style pane shows no clutter.

    Stays: every style that a part of the document refers to, the styles those are based
    on or linked to, and Word's defaults. The built-in styles that Word offers are hidden.
    """
    with zipfile.ZipFile(path) as z:
        parts = [(info, z.read(info.filename)) for info in z.infolist()]
    keep = set()
    for info, data in parts:
        if re.fullmatch(r"word/(document|footer\d*|header\d*|footnotes|endnotes|comments)\.xml", info.filename):
            keep |= set(re.findall(r'<w:(?:pStyle|rStyle|tblStyle) w:val="([^"]+)"', data.decode("utf-8")))

    root = etree.fromstring(next(data for info, data in parts if info.filename == "word/styles.xml"))
    styles = {s.get(W + "styleId"): s for s in root.findall(W + "style")}
    keep |= {name for name, style in styles.items() if style.get(W + "default") == "1"}
    pending = list(keep)
    while pending:
        style = styles.get(pending.pop())
        for tag in ("basedOn", "link") if style is not None else ():
            ref = style.find(W + tag)
            if ref is not None and ref.get(W + "val") not in keep:
                keep.add(ref.get(W + "val"))
                pending.append(ref.get(W + "val"))
    for name, style in styles.items():
        following = style.find(W + "next")
        if name not in keep:
            root.remove(style)
        elif following is not None and following.get(W + "val") not in keep:
            style.remove(following)

    latent = root.find(W + "latentStyles")
    if latent is not None:
        for child in list(latent):
            latent.remove(child)
        latent.set(W + "defSemiHidden", "1")
        latent.set(W + "defUnhideWhenUsed", "1")
        latent.set(W + "defQFormat", "0")

    pruned = etree.tostring(root, xml_declaration=True, encoding="UTF-8", standalone=True)
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
        for info, data in parts:
            z.writestr(info, pruned if info.filename == "word/styles.xml" else data)


def main():
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(encoding="utf-8")
    if len(sys.argv) not in (4, 5):
        sys.exit(__doc__)
    manuscript, bib = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve()
    template = Path(sys.argv[4]).resolve() if len(sys.argv) == 5 else SKILL / "assets/reference.docx"
    for file in (manuscript, bib, template):
        if not file.is_file():
            stop(f"no such file: {file}")
    folder = Path(sys.argv[3]).resolve()
    folder.mkdir(parents=True, exist_ok=True)
    out = folder / f"draft_{datetime.date.today():%Y-%m-%d}.docx"

    with tempfile.TemporaryDirectory() as tmp:
        draft = to_word(manuscript, bib, template, Path(tmp))
        prune_styles(draft)
        try:
            shutil.copyfile(draft, out)
        except OSError:
            stop(f"cannot write {out}; is it open in Word?")
    print(f"built: {out}")


if __name__ == "__main__":
    main()
