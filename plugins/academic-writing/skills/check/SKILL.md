---
name: check
description: >-
  Check the facts of a manuscript with the user ONE BEAT AT A TIME: every
  reference against the bibliography and the paper, every number against its
  source, and every claim about the data or the literature. Use when the user
  says check about a section or beat of the manuscript, asks whether its
  references, numbers or claims are right, or wants its facts verified before
  sending it out. For story, wording and style, use refine; for both in
  one pass, use refine-and-check; for a passage against the style rules only, use
  academic-style.
license: MIT
metadata:
  version: "0.2.0"
---

# Check, one beat at a time

**Check is about the facts, and it is thorough.** A sentence changes only when a
fact needs it. Story and style are the job of `/refine`.

This skill is a preview: it is new and may still change.

Read `${CLAUDE_SKILL_DIR}/../refine/references/beats.md` in full before you
start. It says how to open a beat, present a finding, take the user's answers and
close a beat. `<refine skill folder>` in it is `${CLAUDE_SKILL_DIR}/../refine`.
The steps below say what check adds.

## The steps

### 1. Get the context brief, once per section

As in beats.md.

### 2. Open the beat, and start the fact checker

Give the summary and the prose. In the same message, dispatch the fact checker,
which runs in the background while the user reads. Give it the `For check:` and
`Skipped:` lines of this beat.

**What is still open in the facts.** When the beat's `Facts checked:` hash is the
same, the whole beat needs no new check, but a single fact can still be open.
Collect:

- the points on the beat's `For check:` line, and the facts on its `Open:` line;
- the rows that
  `uv run ${CLAUDE_SKILL_DIR}/scripts/ledger.py show <ledger> --beat "<section> <N>" --open`
  prints: for example an `unverified` one, whose PDF may be on disk by now.

Send the fact checker only these, and say in the summary that only these are
checked. When there are none, skip the fact check.

### 3. Go through the facts

Show the fact checker's lines and blocks, in the order the prose cites them.
A correct reference is one line with its quote, so the user sees the proof. Each
failed block becomes a numbered finding. Show the source's words (`THEY SAY`)
whenever a proposal rewrites a cited claim.

When the user reads a quote and says that the sentence is fair, against the fact
checker's verdict, pass that on: the row becomes `ruled`. Do not ask for a ruling
on a correct reference.

**Every new sentence passes two checks before the user sees it**: the fact
checker's proposals, your own, and any wording from the talk. First the facts,
then the style checker, on these sentences only. One after the other: two
checkers at once correct a version that the other has changed. A form that the
style checker changed goes back to the fact checker only when a number, a
citation or the strength of a claim is different. When they
disagree, give both views in one block, and your recommendation.

**Save round trips.** Send two or three forms in one message when you can guess
the user's next wish: shorter, or without the numbers. When the user asks for
other versions, show several at once, marked `not checked yet`, and check only
the one the user picks, before you apply it.

When you notice a problem of story or style that no fact needs, name it in one
line and leave it to `/refine`.

### 4. Check the user's own edits

As in beats.md, and also:

- send every changed sentence that holds a fact to the fact checker (start it now
  if it does not run yet), then to the
  style checker;
- run `uv run ${CLAUDE_SKILL_DIR}/scripts/ledger.py check <ledger>` (`python3`
  where uv is not installed): it names the rows whose sentence is no longer in
  the manuscript;
- when a cut qualifier stood beside a number, the number now claims more: have it
  checked on the wider base.

### 5. On "done", close the beat

1. Send "close the beat" to the fact checker. It checks every fact again, sets
   every row of the beat to its current status, and sets the row of a sentence
   that is gone to `cut`. Skip this when no sentence changed since its last
   check: its rows are current.
2. Close the beat as in beats.md, with the line `Facts checked: …`. Remove the
   `For check:` points that are now checked. Renew the `Style checked:` line only
   if its hash was the same when you opened the beat, and the style checker has
   passed every sentence that changed since.
3. A beat with a fact that is not `correct` or `ruled` is still open; name the
   fact, and write it on the `Open:` line of the beat notes, also when the user has
   answered but the repair is still to come. A number or a claim has no ledger
   row, so this line is its only record. A skipped claim without a citation is settled. A skipped wrong number or
   reference is not: name it here, once.

### 6. After the section's last beat, close the section

Read the whole section once, from disk, and go through every point:

- each group size and each number that returns: equal wherever it stands;
- one source cited twice within a few sentences;
- `uv run ${CLAUDE_SKILL_DIR}/scripts/ledger.py check <ledger>` prints no faults.

Give each problem as a numbered finding. A change here opens its beat again: for
that beat, do step 5 once more, so that its records match the final text. Then list what is still missing in this
section, as `/refine` does when it closes a section:
`bash ${CLAUDE_SKILL_DIR}/../placeholders/scripts/list-placeholders.sh <manuscript file>`.
Say plainly whether the section is closed, or name what is still open.

## The fact checker

It lives for one section, and gets changed sentences, rulings, proposals and
"close the beat" later.

> Why: the main context is kept for the beat and the talk with the author. You
> check the facts, so the papers, the scripts' output and the ledger stay out of
> it. The author reads every block you return, so a wrong verdict costs a real
> decision.
>
> Read `${CLAUDE_SKILL_DIR}/references/facts.md` in full, and follow it.
> Beat: `<section> <N> "<name>"` in `<manuscript file>`. Check every
> reference, every number, and every claim about the data or the literature
> that has no citation, in the prose, the captions, the tables and the figures.
> Task: `<"check the whole beat" or "check only these facts or sentences: …">`.
> The article's own results are in `<the Results section, and the scripts or
> reports behind it>`. While the text was refined, these
> points were left for you: `<the "For check:" list, or nothing>`. The author
> skipped, so do not raise again: `<the "Skipped:" lines, or nothing>`. Write the
> ledger rows in `<ledger file>` with `${CLAUDE_SKILL_DIR}/scripts/ledger.py`.
> Return one line per fact that passes, and one block (with a `PROPOSE` line) per
> fact that fails, in the order the prose cites them. End with the ledger rows
> you added, changed or cut, one line each.
>
> Stay ready for later messages: the next beat of the section, with its task; a
> changed sentence to check again; the author's ruling on a row (set it to `ruled`); "close the beat" (check every
> fact again, set every row of the beat to its current status, set rows whose
> sentence is gone to `cut`); one or more proposals (return, for each, whether
> the sources and the article's results support it, or the smallest change
> that makes it true).
