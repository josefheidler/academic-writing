#!/usr/bin/env bash
# Print a short hash of one beat, to tell whether it changed since its last check.
# Usage: beat-hash.sh <manuscript file> "<beat marker text>"   e.g. "introduction beat 3"
# A beat runs from its marker to the next beat marker or heading. Its prose, tables, captions and
# image files count: a figure that was drawn again can show other numbers. Comments do not count,
# nor does a heading directly after the marker.
set -euo pipefail
beat=$(awk -v m="<!-- $2:" '
  # The text of a line after its comment; a comment can go on over several lines.
  function after(s,  i) {
    i = index(s, "-->"); comment = !i
    s = i ? substr(s, i + 3) : ""; sub(/^[[:space:]]+/, "", s)
    return s
  }
  # A marker of the same section; "<!-- see methods beat 4: why -->" is a note.
  function is_marker(s) { return index(s, section) == 1 && substr(s, length(section) + 1) ~ /^[0-9]+[a-z]?:/ }
  BEGIN { section = m; sub(/[0-9]+[a-z]?:$/, "", section) }
  { sub(/\r$/, "") }
  !on { if (index($0, m) != 1) next; on = 1; $0 = after($0) }
  on && comment { if (index($0, "-->")) $0 = after($0); else next }
  seen_marker++ && is_marker($0) { exit }
  /^<!-- / { $0 = after($0) }
  /^#/ { if (seen) exit; next }
  /[^[:space:]]/ { seen = 1; print }
' < "$1")
[ -n "$beat" ] || { echo "no beat \"$2\" in $1" >&2; exit 1; }
if command -v sha256sum >/dev/null; then hash=(sha256sum); else hash=(shasum -a 256); fi  # macOS has only shasum
# The image files: what stands between "](" and the first file ending, also with spaces or brackets in it.
images=$(printf '%s\n' "$beat" | awk '{
  n = split($0, part, /\]\(<?/)
  for (i = 2; i <= n; i++)
    if (match(tolower(part[i]) " ", /\.(png|jpe?g|svg|pdf|gif|tiff?|webp|eps|emf)[)> \t]/)) print substr(part[i], 1, RSTART + RLENGTH - 2)
}')
if [ -n "$images" ]; then
  while IFS= read -r image; do
    image=${image//\\/}
    file="$(dirname "$1")/$image"
    [ -f "$file" ] || file="$(dirname "$1")/$(printf '%b' "${image//%/\\x}")"  # "my%20map.png"
    if [ -f "$file" ]; then beat="$beat"$'\n'"$("${hash[@]}" < "$file" | cut -c1-64)"; fi
  done <<< "$images"
fi
printf '%s\n' "$beat" | "${hash[@]}" | cut -c1-12
