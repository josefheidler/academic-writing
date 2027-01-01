#!/usr/bin/env bash
# List the placeholders of a Markdown manuscript: marked ones ([...]{.mark}), suspects that carry no mark,
# and empty sections.
# Usage: list-placeholders.sh <manuscript file>
# Output, one line each: MARK|SUSPECT|EMPTY <tab> line <tab> heading <tab> beat <tab> match <tab> text around it.
# A paragraph is read as one text, so a mark can run over several lines and hold brackets of its own.
# HTML comments are skipped (they are not rendered), except that a beat marker sets the beat.
# A reference list is not reported as empty: it is filled when the document is built.
set -euo pipefail
awk '
  BEGIN { OFS = "\t"; heading = "-"; beat = "-" }

  # The paragraph so far is in `par`; starts[i] is where its line number numbers[i] begins.
  function add(s) { n++; starts[n] = length(par) + 1; numbers[n] = NR; par = par s " " }
  function line_of(pos,   i) { for (i = n; i > 1 && starts[i] > pos; i--); return numbers[i] }
  function found(kind, pos, len,   a) {
    a = pos > 40 ? pos - 40 : 1
    print kind, line_of(pos), heading, beat, substr(par, pos, len), substr(par, a, len + 80)
  }
  function spaces(len,   s) { s = ""; while (len-- > 0) s = s " "; return s }
  # Where the bracket opens that closes at `pos`, or 0. An escaped bracket is text.
  function opening(s, pos,   depth, c) {
    for (depth = 0; pos > 0; pos--) {
      c = substr(s, pos, 1)
      if ((c == "]" || c == "[") && substr(s, pos - 1, 1) == "\\") continue
      if (c == "]") depth++
      if (c == "[" && --depth == 0) return pos
    }
    return 0
  }
  function suspects(s, re,   from) {
    for (from = 1; match(substr(s, from), re) && RSTART > 0; from += RSTART + RLENGTH - 1) found("SUSPECT", from + RSTART - 1, RLENGTH)
  }
  function flush_paragraph(   rest, from, open, last) {
    if (n) {
      rest = par
      for (from = 1; match(substr(par, from), /\]\{\.mark[^}]*\}/) && RSTART > 0; from = last + 1) {
        last = from + RSTART + RLENGTH - 2
        open = opening(par, from + RSTART - 1)
        if (!open) continue
        found("MARK", open, last - open + 1)
        rest = substr(rest, 1, open - 1) spaces(last - open + 1) substr(rest, last + 1)
      }
      suspects(rest, "(^|[^A-Za-z0-9])X+([^A-Za-z0-9]|$)|TODO|TBD|FIXME|\\?\\?|@NEW:[A-Za-z0-9_-]*|[Cc]itation needed")
      suspects(tolower(rest), "\\[(refs?|references?|cite|citations?|insert [^]]*)\\]([^(:{]|$)")
    }
    par = ""; n = 0
  }
  # Called at each heading and at the end: is the section above still without text?
  # A heading followed by a deeper heading holds a subsection, so it is not empty.
  function close_section(newlevel) {
    if (level && !filled && newlevel <= level && tolower(heading) !~ /^(references|bibliography|literature cited|works cited)/)
      print "EMPTY", headline, heading, "-", "no text", ""
  }

  { sub(/\r$/, "") }
  NR == 1 && /^---$/ { yaml = 1; next }
  yaml && /^(---|\.\.\.)$/ { flush_paragraph(); yaml = 0; next }
  # A code block. A line such as ```word``` is code inside the text, so its fence holds no other backtick.
  !incomment && /^ ? ? ?(```+[^`]*|~~~.*)$/ { flush_paragraph(); fence = !fence; filled = 1; next }
  fence { next }
  # beat marker, on one line or opening a longer comment: <!-- methods beat 1: who took part -->
  !incomment && /^<!-- [A-Za-z][A-Za-z -]* beat [0-9]+/ {
    flush_paragraph()
    beat = $0; sub(/^<!-- /, "", beat); sub(/:.*/, "", beat); sub(/ *-->.*/, "", beat)
    if (!index($0, "-->")) incomment = 1
    next
  }
  {
    blank = $0 ~ /^[[:space:]]*$/
    # drop the comments of this line, also several on one line
    line = $0; out = ""
    while (1) {
      if (incomment) { p = index(line, "-->"); if (!p) { line = ""; break } line = substr(line, p + 3); incomment = 0 }
      p = index(line, "<!--"); if (!p) break
      out = out substr(line, 1, p - 1); line = substr(line, p + 4); incomment = 1
    }
    line = out line
  }
  blank { if (!incomment) flush_paragraph(); next }
  yaml { add(line); flush_paragraph(); next }
  line ~ /^#+ / {
    flush_paragraph()
    match(line, /^#+/); close_section(RLENGTH)
    level = RLENGTH; headline = NR; filled = 0
    heading = line; sub(/^#+ */, "", heading); sub(/ *\{[^}]*\} *$/, "", heading)
    beat = "-"
    add(line); flush_paragraph(); next
  }
  line ~ /[^[:space:]]/ { if (line !~ /^:::/) filled = 1; add(line) }
  END { flush_paragraph(); close_section(0) }
' "$1"
