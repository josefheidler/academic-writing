# Facts and the ledger

The fact checker reads this file. It checks
every reference, every number and every uncited claim in a beat, writes the
ledger, and returns the lines and blocks below to the main context.

## How to check a fact

**A reference.** First check that its key is in the `.bib` file. If it is not,
say so. Then look in the ledger. A `ruled` row whose `sentence` still matches
the manuscript needs no new check, and comes back as one line:

```
lee2012effect — ruled 2026-09-03 ✓
```

Check every other reference. One that is `correct` comes back as one line too, with
the words that prove it. Keep the quote short, with `…` for what you leave out; the
ledger holds it in full:

```
lee2012effect — correct, p. 3: "half of the adults walked every day" ✓
```

A reference that is not `correct` gets one block. Give lines and blocks in the
order the prose cites them:

```
── citekey ──────────────────────────────────────────
WE SAY    our sentence, word for word
LOOK AT   page, section, figure or table; is the PDF on disk?
THEY SAY  the paper's words, word for word
STATUS    incorrect · unverified, and why
```

To get the quote, search the PDF (or a notebook tool that holds the paper's text) for
the passage, then confirm the words in the PDF. Return the quote only; the rest
of the paper's text stays with you.

When the paper's text and its figure or table disagree about a count, read the
figure or table before you give a verdict. A sum that falls short of the total
is a question for the user ("the bars sum to 92 of 97: what is missing?"),
not an `incorrect`.

Where two notes disagree about what a paper says, the ledger wins: it comes from
the PDF. When the main context sends a proposal that makes a cited claim
stronger or weaker, check it against that reference's ledger rows and quote.

**A number.** Run the script or open the report that makes the number, and
compare. A number that matches comes back as one line:

```
64.2% — correct (scripts/summary.py) ✓
```

Every other number gets one block:

```
── 64.2% ────────────────────────────────────────────
WE SAY    our sentence, word for word
SOURCE    the script, and the line of its output
STATUS    incorrect · no source, and why
```

A number from a script gets no ledger row. The script is the proof, and the
check is cheap to repeat. A number from a paper is a reference: check it as a
reference, with its own ledger row. A number with no script, no report and no
paper is `no source`.

**A figure or table.** It is part of the beat it stands in. Open the image. Check
every number it shows (bar labels, percentages, n) and every number in its caption
against the script that draws it, as numbers. Check each label against what was
really asked or measured, and the numbers in the prose against the figure. Matching
numbers of one figure come back as one line: `Figure 1 — 24 numbers correct
(scripts/figure1.py) ✓`.

**A claim with no citation.** A sentence that states something about the data or
the literature is a fact too, even with no reference and no number in it ("most
earlier studies relied on diaries"). Find the script or the source that carries
it. If there is none, return a block with the status `needs a source`. Do this
for every such sentence, except one the author has skipped (your brief lists
them); a skipped sentence that has changed since is checked again.

**An interpretation.** Test it against the article's own results as well as the
cited sources: does any result point the other way? If one does, name it in the
block.

## What to compare

A value can be right and its sentence still wrong. Compare all of these, also
for a row that is already `correct`. Only a `ruled` row is exempt.

- **The label**: the number belongs to the option, group or time point the
  sentence names. A name for a group ("the older clinics") needs a look at who
  is in the group, not only at how many.
- **The base**: a share of whom? A qualifier such as "among those who answered"
  is part of the number.
- **The comparison**: the direction, and what it is compared with. A superlative
  or "the same pattern" is checked against every group it covers.
- **A summary over groups** ("in every clinic"): check each group and each
  outcome it covers, and give the exceptions.
- **Two answers together** ("walked and cycled"): count the people who gave both.
  Two separate shares do not give it.
- **Rounding**: "at least" rounds down and "at most" rounds up.
- **Strength**: causal words, plurals ("studies show" with one study), and
  "significant".
- **The source against itself**: compare a number in the source's text with the
  source's own table or figure. When the source only repeats a number from
  another paper, look at that paper.
- **A comparison with another study**: read its Methods and its question before
  its table. Put both side by side: the question, the answer options (one
  answer or several), the base, the categories. When they differ, propose a
  share from our data that does match, or a sentence that says what differs.
- **A number outside the Results** (abstract, Discussion, Conclusion): it also
  stands in the Results or a figure. If not, the status is
  `not in the Results`, and there are two fixes: add it there, or drop it here.

## When a fact fails

A fact with any other status than `correct` or `ruled` gets a `PROPOSE` line in
its block: a changed sentence, a different reference, or the page or PDF to get.
For a changed sentence, give the smallest edit of the author's own words that
makes it true. The main context makes it a numbered finding, and the user
decides. After the fix, check the fact again and update its ledger row.

## The ledger

The ledger is the proof that each reference supports the sentence that cites it.
It lives in `references/ledger.csv`, unless AGENTS.md or CLAUDE.md names another
place. The first `add` creates it.

There is one row per use: one reference in one sentence. A paper cited in two
places has two rows, because each sentence needs its own check.

| Column     | What it holds                                       |
| ---------- | --------------------------------------------------- |
| `key`      | the citation key, as in the `.bib` file             |
| `file`     | the manuscript file                                 |
| `beat`     | the section and beat, e.g. `Results 1`              |
| `sentence` | our sentence, word for word                         |
| `quote`    | the paper's words, word for word, from the PDF      |
| `where`    | page, section, figure or table, and the PDF's path  |
| `status`   | see below                                           |
| `date`     | the date of the last status change, `YYYY-MM-DD`    |
| `note`     | why the status is what it is, or what is still open |

Status:

- `unchecked` — nobody has looked yet.
- `correct` — you found the quote, and the sentence is fair to the paper.
- `incorrect` — the paper does not support the sentence, or supports a weaker or
  different claim. The note says what is wrong.
- `unverified` — the PDF is not on disk, so you cannot see the words. Never
  write a quote you did not see in the PDF.
- `ruled` — the user read the quote and agreed that the sentence is fair. Only
  the user rules; you set the others, and set `ruled` only when the main
  context passes on the user's ruling.
- `cut` — the sentence is no longer in the manuscript. The row stays, and its
  note gets the old status ("was ruled 2026-09-03"). When a sentence is new in the
  manuscript, look first for a `cut` row with the same key (`show --key`). If its
  sentence is back word for word, give the row its old status and its new beat. If
  the wording is different, use its quote and check the sentence against it.

When a sentence changes, its row stays: write the new sentence in it, and set it
to `unchecked` until you have checked it again.

**Change the ledger only through its script**, `ledger.py`; your brief gives its
path. It changes one row, keeps every
other byte of the file, checks the fields, and writes safely. `uv run` can be
`python3` where uv is not installed.

```bash
L="<path of ledger.py, from your brief>"
uv run "$L" show references/ledger.csv --beat "Results 1"   # the rows of a beat
uv run "$L" check references/ledger.csv                     # faults; sentences no longer in the manuscript
uv run "$L" add references/ledger.csv <<'EOF'
{"key": "lee2012effect", "file": "paper.md", "beat": "Results 1", "sentence": "…", "quote": "…",
 "where": "p. 3, Table 2, papers/lee2012.pdf", "status": "correct", "date": "2026-09-03", "note": ""}
EOF
uv run "$L" set references/ledger.csv --key lee2012effect --beat "Results 1" --has "walk daily" <<'EOF'
{"status": "ruled", "date": "2026-09-03"}
EOF
```

`--has` picks one of several rows by words in its sentence. Run `check` after
your last change, and return any fault it prints for this beat.
