# Working beat by beat

`/refine`, `/check` and `/refine-and-check` all work this way.

**The unit is one beat.** Doing the work is not the job. **Reading it together
is the job**, and the user sets the pace.

**The user reads first; you follow.** Give conclusions only on prose the user
has read. Move to the next beat when the user says so.

**The user rules; you bring evidence and proposals.** Change the manuscript only
when the user agrees to a numbered finding. The user edits by rewriting, and the
prose stays theirs.

**The main context holds the beat, the findings and the talk with the user.**
Helpers (subagents) do the heavy reading and return only what the user will see.
Dispatch each one with its brief, filled in. It reads from disk and returns text
in the formats below, and nothing else. Continue the same helper (SendMessage)
for later checks: its context already holds the sources or the rules, so a
second check is cheap.

## Beats and their markers

A beat is a `<!-- <section> beat N: ... -->` block in the manuscript file,
e.g. `<!-- results beat 5: outcomes -->`. Typically 80–250 words with a few
references and numbers. It ends at the next beat marker or heading.

**A figure or table belongs to the beat it stands in**, with its caption, and every
step below includes it: the summary, the findings, and both checkers. A figure
that needs a talk of its own can get its own marker, and is then a beat.

A section is the part of the paper under one heading, e.g. Results or Methods,
or a subheading inside one. It holds several beats.

**Number the beats within each main section** (Introduction, Methods, Results,
Discussion), **and name that section in the marker.** A subheading does not start
the count again. Each marker is then unique in the paper, and every record can
cite a beat as "Results 5". A new beat moves only the numbers of its own main
section; numbers that ran across the paper would all move, and break every record
that cites them.

## The context brief

Get it once per section, before the section's first beat. Dispatch the context
reader and wait for its brief. A settled decision stays settled; a finding that
reopens one says so, and says why.

If a beat of the section has no marker, or a marker does not name its section,
the brief proposes a diff that changes only the markers. Show it, and wait for
the user's OK.

**Context reader.**

> Why: the main context is kept for the beat and the talk with the author. You
> read the context of one section, so the main context gets a short brief and
> not the files.
>
> Section: `<heading>` in `<manuscript file>`. Read, in this order: the
> section with its `<!-- <section> beat N -->` markers, and its entries in the
> beat notes (`<beat notes file>`); the section before and the section after; the
> story and the settled decisions (`<where AGENTS.md or CLAUDE.md says they are, or
> else the heading "Decisions" in the beat notes>`).
>
> Return, in at most 300 words: each beat as number, name and its job in one
> line; the handover into the section and out of it; every settled decision
> that binds this section, one line each with its source (issue comment,
> beat-notes heading, manuscript comment); what is still open. If a
> beat has no marker, or a marker does not name its section, return a diff that
> changes only the markers, numbered within the main section.

## Opening a beat

Read the beat from disk and run `git diff -U0` on the file. A finding must not
repeat a fix the user already made.

Give a short summary, then paste the beat's prose, so the user can read it in
the terminal:

```
── beat 2 "who took part" ───────────────────────────
WHERE     paper.md › Methods
SIZE      110 words (720 characters)
FACTS     1 reference (6 numbers)
JOB       Describes the sample: adults from three clinics, most of them women.
          Fits: it follows the design and sets up the measures.
```

The heading holds the beat's number and name, from its marker. The JOB line has
two parts. First, what the beat does, in one sentence. Second, your judgement:
does that job fit the section, the beats around it, and the story in the brief?
When the beat holds a figure or a table, add a line for each, and look at the
image itself before you judge whether the text and the figure tell the same story:

```
SHOWS     Figure 1 (caption 45 words): hours of walking in each week
```

Paste its caption, or the table, with the prose. `FACTS` counts their numbers too.

**Skip a check that cannot find anything new.** Run
`bash <refine skill folder>/scripts/beat-hash.sh <manuscript file> "<beat marker>"`
(e.g. `"introduction beat 3"`) and compare the hash with the beat's latest
checked lines in the beat notes. The hash covers the prose, the captions, the
tables and the image files, so a figure that was drawn again is checked again:

- `Style checked: <hash>, academic-style <version>, <date>`: the same hash skips
  the style check, if the version is also the one in the `metadata` of
  academic-style's SKILL.md. New rules can find new points in old prose.
- `Facts checked: <hash>, <date>`: the same hash skips the check of the whole beat,
  because its verdicts are recorded. It does not settle what was left open. See
  "What is still open in the facts" in `/check`.

A `Checked:` line from an older version of the skill counts as both. Name the
skipped check in the summary. The same hash means that the text was checked, not
that every finding was settled: show the findings on the beat's `Open:` lines
again. When every check is skipped, and nothing is open, no fact either, say so and offer the next
beat.

## How a finding is presented

A finding is one point the user must answer. **Number every finding**, small
ones included, so the user can answer by number: "1 OK, 3 no". The numbers run on
through the whole beat, whatever the kind of finding: after 1–3 on the story, the
first fact is 4. The next beat starts at 1.

**Every finding is one block.** The heading holds its number and its kind
(story, grammar, polish or fact):

```
── 3 · polish ───────────────────────────────────────
WE SAY    our sentence, word for word
RULE      C6 pronoun target
ISSUE     what is wrong with it
PROPOSE   the edit, in the diff below
```

The `RULE` line names the `academic-style` rule by code and name. A grammar
finding names its G rule (`G4 commas`); an error with no G rule names the
error instead ("subject–verb agreement"). A story finding has no `RULE` line.
A fact finding has the lines of its fact block, with the number in the heading:
`── 1 · lee2012effect ──`.

Give the edit as a fenced `diff` block below the finding, with `-` on the old
lines and `+` on the new, so the user sees what moves. Quote a full paragraph
only when the user asks how the whole thing reads, or when a proposal moves a
sentence: a move can pass every rule and still read badly in place.

**An "OK" has one meaning.** For that:

- The diff shows exactly what the `PROPOSE` line says. When you propose to keep
  the sentence, there is no diff.
- When there are two good ways to fix it, write both out, each with its own
  `PROPOSE` line and diff: `2a`, the one you recommend, and `2b`. "2b" picks the
  second; "2 OK" takes `2a`. When one way is clearly better, give only that one.
- One sentence with several faults is one finding, with a diff that mends them
  all.
- "All OK" accepts the proposals. It does not answer a question: ask that again.
- When a reply could mean two things, ask which one. Apply nothing until then.

**"Skip" drops the finding**, with no discussion. Write `Skipped: "<the
sentence>", <the point>` in the beat notes, and do not raise that point again
while the sentence stays the same.

Try the smallest edit of the user's own sentence first. Show a rewrite only when
that fails.

If you have no proposal, say so, and end the block with a direct question. "I do
not know what to do with this one" opens a conversation. It is better than a fix
invented to fill the slot.

**Two or three findings, then wait.** The user reads them one at a time. Hold
the rest for the next message. Small grammar fixes in one beat can share one
finding and one diff.

## The user's answers and edits

Apply each finding the user agrees to ("1 OK"), and only that one.

The user may also edit the Markdown directly. Wait for that, and stay on the
same beat. Always check the user's edits. Read the diff (`git diff -U0` on the
file), and run
`uv run <refine skill folder>/scripts/check_edits.py <manuscript file>`
(`python3` where uv is not installed). It lists the changed beats and the
invisible spaces an editor added. Then report:

- what changed, and what it fixed;
- what it broke: a handover that no longer lands, a marker that no longer
  matches its prose;
- anything that now contradicts a section next to it;
- what a cut left behind: read the next sentence as someone who never saw the
  cut text (its pronoun, its "also", its comparison). Search the beat notes for
  an earlier decision to keep what was cut.

Keep the idea under hurried grammar. The idea is the part that matters. Point
out a change of meaning; do not smooth it over in silence.

When the user rejects a word or form of yours because it sounds generated, add it
to the `Rejected words` line of the paper choices, as `academic-style` describes,
and tell the style checker, if it runs.
Never write into the folder of a skill: an update of the plugin deletes it.

**Their edits are found against the last version in git.** So save a version when a
beat is closed; otherwise your own changes show up as theirs. Before the first
time in a session, ask once: "May I save a version (a git commit) after each
finished beat?" Commit only the manuscript, the beat notes, the ledger, the
record of decisions and the file with the paper choices, and never push. If the user says no, keep in mind which changes
are yours. If the manuscript is not in git, say what that costs, and offer to set
it up.

## When a beat is done

The user can say "done" at any time. Otherwise ask "done after these?" in the
same message as the last findings. After that question, any yes ("yes", "ok",
"yes, ok") accepts those findings and finishes the beat. If the answer also holds
a question, a "no" to a finding or a new wish, deal with that first, then ask
again. When you did not ask, a bare "OK" only accepts the findings. A question
that a yes leaves unanswered does not hold the beat open: write it on the `Open:`
line, and name it when you close.

When the user is about to clear the session, close the open beat first, or note
what is open: the helpers end with the session.

**To close a beat:**

1. Renumber the markers if the beats moved (and the `beat` field of their ledger
   rows, with `ledger.py` of `check`), and move the beat's long comment to
   the beat notes. Keep only the one-line marker in the manuscript.
2. End the beat's entry in the beat notes with these lines, in place of its
   older ones: `Open: …` for each finding the user left unanswered,
   `Skipped: …`, `For check: …`, and the checked lines. Leave out the empty ones.
3. Write what was settled in this beat, with its reason, to the record of
   decisions. AGENTS.md or CLAUDE.md says where that is; if neither does, it is the
   heading `Decisions` at the top of the beat notes file. When the user ruled against a
   checker's caution, record the caution too, and do not raise it again.
4. When you noticed a doubtful fact in another beat, add it to that beat's
   `For check:` line in the beat notes.
5. Save a version, if the user agreed to that.
6. Say plainly what is closed and what is still open.

**A checked line holds the hash of the text that checker has seen.** Run
`beat-hash.sh` when you send it the beat, and again right after you apply a
wording that it proposed or passed. If the beat's hash is different at the
close, the beat holds an unchecked edit: send that edit first.

## The beat notes

A beat gathers working notes while it is drafted: sources, bases, subgroup
checks, what was left out and why. In the manuscript they bury the prose. When
the beat closes, move its comment, word for word, to the beat notes file, under
one heading per beat. The manuscript keeps only
`<!-- <section> beat N: short name -->`. Notes on the title, the authors, a
figure or the funding go to the beat notes too. Comments that outline unwritten
sections stay where they are.

The file is `beat-notes.md` beside the manuscript, unless AGENTS.md or CLAUDE.md
names another place. The decisions go to the record of decisions; the notes hold
the evidence behind them.

If beats are renumbered, write the old-to-new map at the top of the notes file,
because older records use the old numbers.

## The style checker

It lives for the session, and gets changed sentences, the user's diff and your
proposals later.

> Why: the main context is kept for the beat and the talk with the author. You
> hold the `academic-style` rules, so they never enter the main context. The
> author decides every finding, so a finding with no rule behind it, or one that
> reopens a settled decision, wastes the author's time.
>
> Load the `academic-style` skill and read all five rule files. Read "How a
> finding is presented" in `<refine skill folder>/references/beats.md`. Read the
> paper choices in `<AGENTS.md or CLAUDE.md>`. The settled decisions for this
> section are: `<the list from the context brief>`. The author skipped, so do not
> raise again: `<the "Skipped:" lines, or nothing>`. Before a proposal that
> applies a rule's default (an A rule above all), look for a recorded decision
> on it in that list, the manuscript's comments and the beat notes.
>
> Task: `<"check the whole beat" or "check only these sentences: …">`
> Beat: `<section> <N> "<name>"` in `<manuscript file>`, with its captions, its
> tables and the words inside its figures (open the image). Read the beats before
> and after it too. Return every grammar and polish finding, in the order of
> the prose, each as a block with its `RULE` line and a `diff`. Check each
> proposal against all the rules, S and T above all, before you return it. Leave
> story to the main context. Open no papers, scripts or reports, and keep every
> number, citation and cited claim in your proposals as it is.
>
> Stay ready for later messages: a changed sentence; the author's diff (return
> polish findings on it); one or more proposals from the main context (return,
> for each, "passes", or the rule it breaks and a form that passes and keeps
> its facts).

If the paper's "Paper choices" list is missing or incomplete, ask the author
before the first style check, as `academic-style` describes, and record the
answers. The style checker cannot ask the author.
