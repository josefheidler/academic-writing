---
name: md-to-pdf
description: >-
  Build a designed two-column PDF of a Markdown manuscript, ready to post as a
  preprint, with linked citations, figures and tables. Use when the user wants a
  preprint, a PDF of the paper, or a version of the manuscript that looks like a
  published article.
license: MIT, except assets/apa.csl (CC BY-SA 3.0) and assets/fonts (SIL OFL 1.1)
compatibility: Needs uv, and the internet for the first build.
metadata:
  version: "0.2.0"
---

# Markdown to PDF

The result is a PDF that looks like a journal article and says on every page
that it is a preprint and not peer reviewed. It is built from the same
manuscript as the Word draft of `md-to-word`. This skill is a preview: it is new
and may still change.

## Steps

1. Check that the manuscript is complete in one Markdown file: title, authors
   and affiliations, the text, and the declarations. If a part is in another
   file, or stands in two places, tell the user and propose the edit that brings
   it together once. The author decides. `assets/manuscript.md` is the default
   title page and order of sections; propose a missing part in that form.
2. Run the check of the `placeholders` skill (if it is not installed, read for
   gaps yourself) and tell the user what is open. A
   title-page line or a section that is empty, or holds only a mark, stays out
   of the PDF. A gap inside real text (`XXXX`, `TODO`, or marked text) shows in
   yellow, so a PDF that goes public must have none.
3. Build:

   ```
   uv run --script ${CLAUDE_SKILL_DIR}/scripts/build-pdf.py <manuscript.md> <references.bib> <output folder>
   ```

   Done when the script prints `built:` and the file, `preprint_YYYY-MM-DD.pdf`.
   A second build on the same day replaces the first. The script stops, and
   leaves an earlier PDF alone, on a citation with no bib entry, a figure that
   does not exist, or content that has no place in the PDF: it names the content
   and where it can go. Propose that edit to the user. It also stops on a table or
   figure longer than one page: see "Longer than one page".
4. Look at every page of the PDF. Check that each figure is readable and stands
   near its text, that no table is cut off, and that the last page is in order.
   If you cannot see the pages, say so.
5. Give the user the path of the file, what was left out, and the warnings of the
   script. Whether and where to post it is the author's decision.

## Title page

Everything before the first section. Each line is optional, and any other text here
stops the build. Only the authors' email addresses, in a line with nothing but names,
addresses and ORCID iDs, and the `**Length:**` line stay out without a message:

| Line | Where it goes |
| --- | --- |
| `**Article type:**` | above the title |
| `**Running head:**` | top of page 2 and later; without it, the title |
| `**Preprint DOI:** 10.1234/abcd` | top of page 1, as a link, and in "Cite as" |
| `**Authors:** Ann Lee^1^, Bo Kim^1,2^` | names under the title; numbers at the end |
| `^1^ Department, University, City` | "Author Details", before the references |
| `**Corresponding author:**` | "Author Details" |
| `Ann Lee: ann@example.org (0000-0000-0000-0000)` | the ORCID link in "Author Details"; the address stays out |
| `**Date:**` | gives the year of "Cite as"; without it, this year |
| `**Cite as:**` | replaces the citation that the build makes when there is a DOI |

A server often gives the DOI before the paper is public. Then add it, and build
again.

`## Highlights`, `## Abstract` and `## Keywords` go to page 1. An abstract with
labels has one paragraph for each: `**Background:** Text.`, or a small heading,
`### Background`, above it.

## Figures and tables

The caption opens with the number, written by hand; `@fig:name` does not work.
"Figure 1A" and "Table 2" in the text then become links.

```
![**Figure 1.** Hours of walking in each week.](figures/hours.png)

| Town | Groups |
|:-----|-------:|
| Northtown | 4 |

: **Table 1.** Groups in each town.

*Note.* Groups were counted in May.
```

Figures can be PNG, JPG, SVG or PDF. A wide figure or table goes across both
columns at the top of a page, and a small one stays in its column. To choose,
add `{placement=top}`, `{placement=bottom}` or `{placement=column}` straight
after the image, or put the table in a div:
`::: {placement=top}` … `:::`.

### Longer than one page

The build names each such table or figure and its length. Do not choose for the
user: ask what to do, give the choices that fit, and say which one you would take.

For a table:

- split it into two tables at a place that makes sense, each with its own number and
  caption;
- move it to a supplement, and keep a short version or a sentence in the paper;
- shorten it: fewer rows, or shorter text in the cells;
- let it continue in the next column or page, with its head row again:
  `::: {placement=continue}` … `:::` around it. Offer this for a table in one column
  only; a table across both columns would become too narrow.

For a figure: make it smaller (`{width=70%}`), split it, or shorten its caption.

A table or figure that fits a page, but not the rest of the page it lands on, does not
stop the build. The table runs on in the next column, or the figure moves to the top of
the next page, and a `note:` says so. Tell the user; the choices above hold here too.

## Settings

YAML fields at the top of the manuscript:

- `accent: "#1F4E79"`: the colour of headings, lines and boxes (this dark blue is
  the default). The quotation marks are needed.
- `status:`: the words at the top of each page (default "Preprint · Not peer
  reviewed").
- `csl:`: the citation style (default APA 7).
- `lang:`: the language of the text (default `en-GB`). The labels of the design,
  such as "Author Details", stay English.
- `reference-section-title:` (default "References").

For the short name of a group author ("WHO"), add `shortauthor = {WHO}` to its
bib entry.

## Limits

- A table across both columns cannot continue on the next page.
- `assets/article.typ` holds the design, for A4. An update of the plugin
  overwrites changes made there, so change a copy of the whole skill folder.
