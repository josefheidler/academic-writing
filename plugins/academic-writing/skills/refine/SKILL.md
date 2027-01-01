---
name: refine
description: >-
  Refine the text of a manuscript with the user ONE BEAT AT A TIME: story flow,
  wording, grammar and style, and always the user's own edits. Opens no papers
  and checks no numbers, so it is quick while the text is still being formed.
  Use when the user says refine, or wants to work on how a section or beat
  reads. For references, numbers and claims, use check; for both in one pass, use
  refine-and-check. Not for writing new prose.
license: MIT
metadata:
  version: "0.2.0"
---

# Refine, one beat at a time

**Refine is about the text, and it is quick.** The user tries things out, and
sees each new wording straight away. The facts wait for `/check`.

This skill is a preview: it is new and may still change.

Read `${CLAUDE_SKILL_DIR}/references/beats.md` in full before you start. It says
how to open a beat, present a finding, take the user's answers and close a beat.
`<refine skill folder>` in it is `${CLAUDE_SKILL_DIR}`. The steps below say what
refine adds.

## The facts stay as they are

- A proposal keeps each number, each citation and the strength of each cited
  claim. When a better sentence needs one of them changed, or the user's own edit
  changes one, add a line to the finding: `FOR CHECK  64%`. If the sentence can
  only be mended by changing a fact, propose to keep it, and put it on the list.
- At the close, write that list in the beat notes as `For check: …`. A point on
  it is postponed, not decided, so it stays out of the record of decisions.
- Open no papers, scripts or reports. When the user wants a fact checked now,
  use the `check` skill on that sentence.

## The steps

### 1. Get the context brief, once per section

As in beats.md.

### 2. Open the beat, and give feedback on the story

Give the summary and the prose. The FACTS line ends with `not checked`. If the
beat's job is wrong, everything after it is wrong, and this is the cheap place to
correct it.

Give your story findings in the same message, below the prose: does this beat earn its
place, or does its content already stand elsewhere? Does the prose do the job
from the summary, follow from the beat before, and set up the beat after? Judge
it against the brief.

### 3. Work on the wording

Answer straight away, with no helper in between. When the user asks for other
versions, show several at once as a short list (a, b, c), without diffs, and say
which one you would take. When the user edits the file, read the edits as
in beats.md; their grammar and style wait for step 4.

Stay here until the user says the wording is done.

### 4. On "done", check grammar and style once

Dispatch the style checker on the whole beat, or skip it when the hash and the
version are the same. Show its findings, with "done after these?" The user takes
or leaves each one. Apply those the user takes.

### 5. Close the beat

As in beats.md, with the line `Style checked: …`. Leave an older `Facts checked:`
line as it is: `/check` compares its hash and sees what changed.

### 6. After the section's last beat, close the section

Read the whole section once, from disk. Look for what no single beat shows, and
go through every point:

- content that stands in two beats;
- the first sentence of each beat against the last sentence of the one before:
  the handover lands;
- each term: defined once, at its first use, and the same in every beat;
- each comparison between groups: one form throughout.

Give each problem as a numbered finding. A change here can touch a closed beat:
send the changed sentence to the style checker, renew its line, and save a version
if the user agreed to that.

Then show what is still missing in this section. Run
`bash ${CLAUDE_SKILL_DIR}/../placeholders/scripts/list-placeholders.sh <manuscript file>`,
keep the lines that fall inside the section, and give them as one short list.
Leave this out if the `placeholders` skill is not installed.

Say plainly whether the section is closed, or name what is still open, and add
that its facts are not checked yet.
