---
name: md-to-word
description: >-
  Build one Word file from a Markdown manuscript, with the title page,
  citations, reference list, figures and simple formatting. Use when a draft
  goes to a co-author or a supervisor, or when the user asks for a Word or .docx
  copy of the manuscript.
license: MIT, except assets/apa.csl (CC BY-SA 3.0)
compatibility: Needs uv, and the internet for the first build.
metadata:
  version: "0.2.0"
---

# Markdown to Word

The result is a review draft: **the whole paper in one file**, from the title
page to the references. It keeps the yellow placeholder marks, so that the
reader sees what is still open. This skill is a preview: it is new and may still
change.

## Steps

1. Check that the manuscript is complete in one Markdown file: title, authors
   and affiliations, the text, and the declarations (funding, conflicts of
   interest, and any others the paper has). If a part is in another file, or
   stands in two places, tell the user and propose the edit that brings it
   together once. The author decides. Do not join files silently.
   `assets/manuscript.md` is the default title page and order of sections. When a
   part is missing, propose it in that form. Leave a paper that has its own form
   as it is.
2. Run the check of the `placeholders` skill (if it is not installed, read for
   gaps yourself), and tell the user which marks the
   reader will see. The build also highlights gaps that have no mark (`XX` or
   longer, `TODO`, `TBD`, `FIXME`), so propose the mark for them in the
   manuscript, or ask if one is real text.
3. Build:

   ```
   uv run --script ${CLAUDE_SKILL_DIR}/scripts/build-docx.py <manuscript.md> <references.bib> <output folder>
   ```

   Done when the script prints `built:` and the file, `draft_YYYY-MM-DD.docx`. A
   second build on the same day replaces the first; if the user has edited that
   Word file, rename it before you build. The script stops, and writes nothing,
   on a citation with no bib entry or a figure that Word cannot show (PDF, EPS).
4. Give the user the path of the file and the counts that the script printed, and
   say that nobody has looked at its pages yet.

## How the manuscript is read

- `#` is the title (or `title:` in the YAML header), `##` a section and `###` a
  subsection. Everything before the first section is the title page. The
  text runs on without page breaks.
- HTML comments, such as beat markers, do not reach the Word file. The HTML tags
  for superscript, subscript, bold, italic and line break work. An image or a table in
  HTML stops the build, and any other tag gives a warning.
- The References list is made from the citations. The manuscript needs no
  heading for it.
- Three YAML fields change the defaults: `lang:` (default `en-GB`), `csl:` (the
  citation style, default APA 7) and `reference-section-title:`.

## Counts

The build counts words and characters (with spaces) of the abstract and the main
text, and the figures and tables. To show them in the Word file, the manuscript
needs this line, usually on the title page:

```
**Length:** [counts]{.counts}
```

If the line is missing, or a length is written there by hand, propose it once.
The main text leaves out the title page, highlights, keywords, abstract,
headings, figures, tables, captions, declarations and references; citations in
the text count. `scripts/counts.lua` lists the sections that it leaves out.
Journals count in different ways, so say what is counted when you compare the
numbers with a limit.

## Group authors

APA writes `(National Health Agency [NHA], 2020)` at the first citation and
`(NHA, 2025)` after that, or `(NHA, 2020)` at once if the text has already said
"National Health Agency (NHA)". For this, the bib entry needs the short name:

```
author      = {{National Health Agency}},
shortauthor = {NHA},
```

Without `shortauthor`, the full name stays everywhere, which is also correct
APA. If the text uses an abbreviation for a group author whose entry has no
`shortauthor`, propose the line.

## The look

`assets/reference.docx` holds it: A4, 1-inch margins, Times New Roman 12, double
spacing, continuous line numbers, page number in the footer, captions at 10 pt.
To change it for one paper, edit a copy of `scripts/make-reference.py`, run
`uv run --script <copy> <template.docx>`, and give the template to the build as a
fourth argument. An update of the plugin overwrites changes made in the skill's own
folder.
