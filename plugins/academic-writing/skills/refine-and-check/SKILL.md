---
name: refine-and-check
description: >-
  Refine the text of a manuscript and check its facts in one pass, ONE BEAT AT A
  TIME: story, wording, grammar and style, and every reference, number and claim.
  The slow, thorough way. Use when the user asks for both, e.g. "refine and check
  the Discussion". For the text only, use refine; for the facts only, use check.
  Not for writing new prose.
license: MIT
metadata:
  version: "0.2.0"
---

# Refine and check, one beat at a time

This skill joins two others and adds only the order of the work. Before you
start, read in full:

- `${CLAUDE_SKILL_DIR}/../refine/references/beats.md`: how to open a beat,
  present a finding, take the user's answers and close a beat. The
  `<refine skill folder>` in it is `${CLAUDE_SKILL_DIR}/../refine`.
- `${CLAUDE_SKILL_DIR}/../refine/SKILL.md`: the work on story and wording.
- `${CLAUDE_SKILL_DIR}/../check/SKILL.md`: the work on the facts, and the brief
  of the fact checker.

Both SKILL.md files name their own folder with the variable `CLAUDE_SKILL_DIR`.
Write the real path in its place, in every command and in the brief of the fact
checker: `${CLAUDE_SKILL_DIR}/../refine` for the first, and
`${CLAUDE_SKILL_DIR}/../check` for the second.

**The order for each beat: facts, text, changed facts, style.** The facts come
first, because a false sentence is not worth refining. They come again after the
text, because new wording can change what a sentence claims. Style comes last,
because every step before it can still change a sentence.

This skill is a preview: it is new and may still change.

Where the order here differs from the steps in those files, this file wins.

## The steps

### 1. Get the context brief, once per section

As in beats.md.

### 2. Open the beat

Give the summary and the prose, with your story findings below it. In the same
message, dispatch the fact checker on the whole beat. It runs in the background
while the user reads. When the beat's `Facts checked:` hash is the same, send it only
what is still open, as in check, step 2.

### 3. Settle the facts

Show the fact checker's lines, and its failed blocks as numbered findings. A new
wording here passes the fact checker before the user sees it. Its style waits for
step 6.

### 4. Work on the story and the wording

As in refine, step 3: answer straight away, with no helper in between. A proposal
keeps the numbers, the citations and the strength of the claims. When one of them
has to change, say so in the finding; step 5 checks it. Stay here until the user
says the wording is done.

### 5. Check the facts that changed

Send the fact checker (start it now if it does not run yet, with these sentences as
its task) every sentence that is new or different since it last saw
the beat, the user's own edits included. The other sentences keep their verdict.
It updates the ledger rows, and sets the row of a sentence that is gone to `cut`.
Show only what fails, as findings. Skip this step when no sentence changed.

### 6. Check grammar and style once

Dispatch the style checker on the whole beat, or skip it when the hash and the
version are the same. Show its findings, with "done after these?" A form that
changes a number, a citation or the strength of a claim goes to the fact checker
before the user sees it.

### 7. Close the beat

If any sentence changed since the fact checker last saw the beat, a style fix
included, send it "close the beat" first. It brings the ledger rows to the final
sentences, and its `Facts checked:` hash is then the hash of the final text.

Then close as in beats.md, with both lines: `Facts checked: …` and `Style
checked: …`. Remove the points under `For check:` that are now checked. A beat with a fact
that is not `correct` or `ruled` is still open, as in check, step 5.

### 8. After the section's last beat, close the section

Read the whole section once, from disk, and go through the lists in refine, step
6, and in check, step 6. Close each beat that changes here once more, as in step 7.
Show what is still missing once.
