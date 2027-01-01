# Changelog

The plugin's version lives in `plugins/academic-writing/.claude-plugin/plugin.json`, and each skill carries the same number in its `metadata.version`. The project follows [semantic versioning](https://semver.org/): while it is 0.x, any release may change how a skill works.

## 0.2.0 — 2027-01-01

`refine` is now two skills: `refine` for the text, `check` for the facts. `refine-and-check` does both. Three skills are new: `placeholders`, `md-to-word` and `md-to-pdf`.

### Added

- `check` (preview): checks references, numbers and claims, one beat at a time. It holds the fact checking that was part of `refine`, and does more of it: a number's label, base and comparison, claims without a reference, interpretations against the article's own results, and whether a comparison with another study is like for like.
- `check`: `ledger.py` changes one ledger row at a time and leaves the rest of the file untouched. A cut sentence keeps its row, with the status `cut`.
- `refine`: `check_edits.py` lists the beats you changed and the invisible spaces an editor added.
- `refine-and-check` (preview): does both for each beat, in the order facts, text, changed facts, style.
- `placeholders`: a new skill that marks and lists what the manuscript still needs, empty sections included.
- `md-to-word` (preview): a new skill that builds one Word file from the Markdown manuscript, for co-authors: title page, APA 7 citations and reference list, figures, double spacing, line numbers and page numbers. The short name of a group author ("WHO") comes from `shortauthor` in the `.bib` entry. Gaps such as "XXXX" turn yellow also without a mark, and the build counts the abstract, the main text, the figures and the tables. A default title page and order of sections come with it.
- `md-to-pdf` (preview): a new skill that builds a designed two-column PDF from the same manuscript, ready to post as a preprint: highlights, framed abstract, APA 7 citations, author details, and links from the text to figures, tables and references. Every page says "Preprint · Not peer reviewed". What is not filled in stays out of the PDF. The colour can be set for each paper. Content that has no place in the design stops the build, so nothing is lost in silence.
- Word and PDF need only uv: pandoc, Typst and the font come in fixed versions.

### Changed

- A beat now runs to the next beat marker or heading, and a figure or table belongs to the beat it stands in, with its caption. The skills check it with the beat, and look again when the image file changes. Beats with a figure, or with text after a comment, are therefore checked once more.
- A correct reference is shown as one line with its quote. The full block is for problems.
- `check`: a beat with unchanged text is no longer skipped while one of its facts is open. Only the open facts are checked.
- Claude asks once per session whether it may save a version (a git commit) after each finished beat.
- Words that you reject as machine-sounding are kept with the paper, not in the plugin.
- `refine`: works on story, wording, grammar and style only. It opens no papers and checks no numbers. New wordings are shown at once, and grammar and style are checked once per beat, when you say it is done.
- Facts and style are recorded as checked on separate lines in the beat notes, so refining a beat never makes `check` skip its facts.
- Beat markers name their section and are numbered within it (`<!-- results beat 5: outcomes -->`). For older markers, the skill proposes the change and waits for your OK.
- The diff of a finding shows exactly what it proposes. Two good fixes are written out as `2a` (recommended) and `2b`. "Skip" drops a finding until its sentence changes.
- The skill asks "done after these?" with the last findings of a beat, and a yes closes it.
- Closing a section follows a fixed checklist, and lists what is still missing in that section.

### Fixed

- The beat hash ignores a beat's long comment and a heading right after its marker, and is the same on Windows and Linux.

## 0.1.0 — 2026-10-31

First public release, ported from the prototypes built while drafting a real article.

### Added

- `academic-style`: a style guide for academic prose. It has 64 rules in five groups (clarity and story, academic conventions, claim strength, AI tells, grammar), and each rule comes with its reason and an example. It passed three rounds of blind tests: 8/8, 13/13 and 27/27 planted problems caught, with no false findings on clean passages.
- `refine` (preview): refines a manuscript with the author one beat at a time. It covers story, grammar and polish, checks every reference against its source through a reference ledger, and checks every number against the script that made it. Three helper subagents (context reader, fact checker, style checker) keep the heavy reading out of the main conversation. An unchanged beat skips its checks.
