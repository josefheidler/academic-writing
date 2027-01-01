---
name: placeholders
description: >-
  Mark and list the placeholders of a manuscript (a missing number, sentence or
  citation) and its empty sections. Use when a placeholder goes into the text,
  when the user asks what is still open or missing, and before a draft goes to
  co-authors or a journal.
license: MIT
metadata:
  version: "0.2.0"
---

# Placeholders

A **placeholder** is text that holds the place of something the paper still
needs: a number, a sentence, a citation. Every placeholder carries one mark,
so that co-authors see it and nothing ships with it.

## The mark

Write every placeholder as a pandoc highlight span:

```
among the [X]{.mark} adults who were invited
[the ethics sentence, from the clinic]{.mark}
```

Pandoc renders it yellow in Word, `<mark>` in HTML and `#highlight` in Typst
(tested with pandoc 3.10.1). Keep the class alone: an extra attribute, e.g.
`{.mark owner="Kim"}`, drops the highlight in Word. Record who or what the
placeholder waits for in the beat notes or the issue tracker, beside the beat's
other open points.

## The check

1. Run `bash ${CLAUDE_SKILL_DIR}/scripts/list-placeholders.sh <manuscript file>`.
   It prints one line per:
   - **MARK**: a marked placeholder;
   - **SUSPECT**: text that looks like a placeholder but has no mark (a lone `X`,
     `XX` or longer, `TODO`, `TBD`, `FIXME`, `??`, `@NEW:topic`, `[ref]`, `[cite]`,
     `[citation]`, `[insert …]`, "citation needed");
   - **EMPTY**: a heading with no text below it. A reference list is left out,
     because it is filled when the document is built.

   It skips HTML comments, because they are not rendered.
2. For each mark, find what it waits for: the beat's entry in the beat notes,
   then the open issues, if the paper has an issue tracker. Done when every mark
   has an owner, or says "owner unknown".
3. For each suspect, propose a mark, or ask whether it is real text (an "X-ray"
   is a suspect too). For each empty section, ask whether it is still to be
   written or can go. The author decides each one.
4. Report one table: placeholder, section and beat, what it waits for. Before
   submission, the check passes only when every line the script still prints is
   text the author has confirmed as real.
