// The design: an A4 page with two columns, a title block across both, and one accent
// colour. It is nobody's journal: no journal name or logo, and the head says what the
// paper is, so that a preprint cannot be taken for a published article.
//
// THE BASELINE GRID. A body line steps one pitch: the leading plus the height of a
// capital. Headings, wide figures and the title block take a whole number of pitches,
// so the lines of the two columns stand beside each other. Everything is measured from
// the fonts, so a change of size or face keeps it right.

#import "droplet/lib.typ": dropcap

#let serif = "Libertinus Serif"     // built into Typst
#let sans = "Libertinus Sans"       // in assets/fonts
#let DEFAULT-ACCENT = rgb("#1F4E79")
#let GREY = luma(35%)
#let LINK-BLUE = rgb("#0000FF")

#let BODY-SIZE = 10pt
#let SMALL-SIZE = 8.5pt             // statements, author details, references, tables
#let CAPTION-SIZE = 9pt
#let HEADING-SIZE = 10.5pt
#let LEADING = 0.62em
#let INDENT = 1em
#let GUTTER = 6mm
#let CELL-PAD = 0.5em

#let PAGE-WIDTH = 21cm
#let PAGE-HEIGHT = 29.7cm
#let MARGIN = (left: 2cm, right: 2cm, top: 2.2cm, bottom: 2.4cm)
#let TEXT-WIDTH = PAGE-WIDTH - MARGIN.left - MARGIN.right
#let TEXT-HEIGHT = PAGE-HEIGHT - MARGIN.top - MARGIN.bottom

// Call these in a context only.
#let body-cap() = measure(text(font: serif, size: BODY-SIZE, "H")).height
#let pitch() = LEADING.em * BODY-SIZE + body-cap()

// ---------------------------------------------------- records for build-pdf.py ----
#let record(kind, ..fields) = context {
  let pos = here().position()
  [#metadata((page: pos.page, x: pos.x.pt(), y: pos.y.pt(), ..fields.named()))#label(kind)]
}
#let main-end = record("main-end")
// For a figure or table taller than the page: build-pdf.py stops and names it. The body
// stays, unseen and with no height, because the links in the text need its label.
#let too-tall(name, height, wide, body) = {
  record("too-tall", name: name, pages: height / TEXT-HEIGHT, wide: wide)
  place(hide(block(height: 0pt, clip: true, body)))
}

// ----------------------------------------------------------- figures and tables ----
// A wide figure at the top or the bottom of a page. The figure and the space beside it
// are made up to whole pitches.
#let grid-float(pos, id: none, name: "", body) = context {
  let height = measure(block(width: TEXT-WIDTH, body)).height
  if height > TEXT-HEIGHT { return too-tall(name, height, true, body) }
  let spare = TEXT-HEIGHT - body-cap() - calc.floor((TEXT-HEIGHT - body-cap()) / pitch()) * pitch()
  let lift = if pos == bottom { spare } else { 0pt }
  let clearance = calc.ceil((height + lift + 1.5 * BODY-SIZE) / pitch()) * pitch() - height - lift
  place(pos + center, float: true, scope: "parent", clearance: clearance, dy: -lift, {
    set align(start)
    record("float-pos", id: id)
    body
  })
}

// A long table that runs on in the next column or page, with its head again.
#let continued(body) = {
  show figure: set block(breakable: true)
  body
}
// A figure or a table in its column. The title block or a wide figure makes the columns of
// a page shorter, and Typst can then print a tall one over the foot of the page. build-pdf.py
// sees that in the record and names it in `overflows`: a table then runs on in the next
// column, and a figure goes to the top of the next page.
#let overflows = sys.inputs.at("overflows", default: "").split(",")
#let in-column(id: none, name: "", is-table: false, body) = context {
  let width = (TEXT-WIDTH - GUTTER) / 2
  let height = measure(block(width: width, body)).height
  if height > TEXT-HEIGHT { too-tall(name, height, false, body) }
  else if str(id) not in overflows {
    record("column-pos", id: id, name: name, is-table: is-table, height: height.pt())
    body
  }
  else if is-table { continued(body) }
  else { place(top + center, float: true, scope: "parent", clearance: 1.5 * BODY-SIZE, block(width: width, align(start, body))) }
}

// A table with its caption above and its notes below, in one piece.
#let table-block(caption: none, body) = block(width: 100%, {
  set align(left)
  block(below: 0.65em, {
    set text(font: sans, size: CAPTION-SIZE)
    set par(justify: true, first-line-indent: 0pt)
    caption
  })
  body
})
#let table-notes(body) = {
  set text(font: sans, size: SMALL-SIZE)
  set par(justify: false, first-line-indent: 0pt, spacing: 0.4em)
  block(above: 4pt, body)
}

// ------------------------------------------------------------- the end matter ----
// A web address breaks after a "/" or a "." only: elsewhere the break reads as part of it.
#let ADDRESS = "https?://\S+"
// A piece too long for that may break after a "_" or a "-" as well.
#let address(m) = m.text.matches(regex("[^/.]+[/.]*|[/.]+")).map(p => {
  if p.text.len() <= 30 { box(p.text) }
  else { p.text.matches(regex("[^_-]+[_-]*|[_-]+")).map(q => box(q.text)).join(sym.zws) }
}).join(sym.zws)

#let small-type(body) = {
  set text(size: SMALL-SIZE)
  set par(first-line-indent: 0pt)
  show regex(ADDRESS): address
  body
}

#let author-details = [#block[]<author-details>]

#let number-gap = 0.5em
#let number-width(digits) = measure("0" * digits).width + number-gap
#let ref-digits = state("ref-digits", 0)
#let ref-start(key, number: none) = {
  record("ref-pos", key: key)
  if number != none {
    context box(width: number-width(ref-digits.get()), align(right, number + h(number-gap)))
  }
}
// `digits` is the length of the longest number, or 0 in an author-date style.
#let references(digits: 0, body) = {
  ref-digits.update(digits)
  set text(size: SMALL-SIZE)
  show link: set text(fill: LINK-BLUE)
  show regex(ADDRESS): address
  context {
    set par(first-line-indent: 0pt, spacing: 0.45em, justify: false,
      hanging-indent: if digits == 0 { 1.5em } else { number-width(digits) })
    set block(spacing: 0.45em)
    body
  }
  record("refs-end")
}

// ORCID's own mark, drawn: as tall as the capitals, so that its line keeps its height.
#let orcid-mark = context box(width: 0.84em, height: measure(text("H")).height,
  place(center + horizon, circle(radius: 0.42em, fill: rgb("#A6CE39"), stroke: none, inset: 0pt,
    align(center + horizon, text(font: sans, size: 0.55em, weight: "bold", fill: white)[iD]))))

// ------------------------------------------------------------------ the paper ----
#let article(
  accent: DEFAULT-ACCENT, kind: none, title: none, short-title: none, lang: "en-GB", status: none, doi: none,
  authors: (), affiliations: (), correspondence: none, cite-as: none,
  key-points-title: none, key-points: (), abstract: (), keywords: (),
  doc,
) = {
  let tint = accent.lighten(86%)
  let (language, ..region) = lang.split("-")

  set document(title: title)
  set text(font: serif, size: BODY-SIZE, lang: language, region: region.at(0, default: none),
    costs: (hyphenation: 60%, orphan: 0%))
  // A name, a product or a label is read as one shape, so a word with a capital is not split.
  show regex("\p{Lu}[\p{L}\p{N}]+"): it => text(hyphenate: false, it)
  set par(justify: true, leading: LEADING, spacing: LEADING,
    first-line-indent: (amount: INDENT, all: false),
    justification-limits: (tracking: (min: -0.01em, max: 0.02em)))
  show math.equation.where(block: true): it => context {
    let height = measure(it).height
    let pitches = calc.ceil((height + 2.8 * BODY-SIZE + body-cap()) / pitch())
    let space = (pitches * pitch() - height - body-cap()) / 2
    block(above: space, below: space, it)
  }

  set page(
    width: PAGE-WIDTH, height: PAGE-HEIGHT, margin: MARGIN, columns: 2,
    header: context {
      let first = here().page() == 1
      set text(font: sans, size: if first { 9pt } else { 8.5pt }, fill: GREY)
      if first {
        if kind != none { text(weight: "bold", fill: accent, upper(kind)) }
        h(1fr)
        status
        if doi != none [ · DOI: #link("https://doi.org/" + doi, doi)]
        v(-0.3em)
        line(length: 100%, stroke: 0.6pt + accent)
      } else {
        short-title
        h(1fr)
        status
        v(-0.35em)
        line(length: 100%, stroke: 0.4pt + luma(70%))
      }
    },
    footer: context align(center, text(size: BODY-SIZE, counter(page).display())),
  )
  set columns(gutter: GUTTER)

  // Every heading takes three pitches from the line above it to the line below it. One
  // that stands straight under its parent (layout.lua marks it) takes one.
  let on-grid(it, size, fill, weight: "bold", style: "normal") = {
    set text(font: sans, size: size, weight: weight, style: style, fill: fill, hyphenate: false)
    context {
      let cap = measure(text("H")).height
      let above = if it.supplement == [after-heading] { pitch() - cap } else { 2 * pitch() - body-cap() }
      block(above: above, below: pitch() - cap, sticky: true, it.body)
    }
  }
  show heading: it => on-grid(it, HEADING-SIZE, accent)
  show heading.where(level: 2): it => on-grid(it, BODY-SIZE, luma(20%))
  show heading.where(level: 3): it => on-grid(it, BODY-SIZE, luma(20%), weight: "regular", style: "italic")

  // Figures: the numbers are the ones the author wrote in the captions.
  set figure(numbering: none, supplement: none, outlined: false)
  show figure: set block(above: 1.3em, below: 1.3em, breakable: false)
  show figure.caption: it => {
    set text(font: sans, size: CAPTION-SIZE)
    set par(justify: true, first-line-indent: 0pt)
    align(left, it.body)
  }

  // Tables: three rules and no others.
  set table(stroke: none, inset: (x: CELL-PAD, y: 0.32em))
  set table.hline(stroke: 0.4pt)
  show table: it => {
    set text(size: SMALL-SIZE)
    set par(justify: false, first-line-indent: 0pt, leading: 0.45em)
    block(stroke: (top: 0.7pt, bottom: 0.7pt), below: 4pt, it)
  }

  let label-text(fill: accent, body) = text(font: sans, weight: "bold", fill: fill, body)

  show <author-details>: _ => {
    set text(size: SMALL-SIZE)
    set par(first-line-indent: 0pt, justify: false)
    show regex(ADDRESS): address
    let item(body) = block(spacing: LEADING + 0.5em, breakable: false, body)
    let marks(a) = if a.affil.len() > 0 { super(a.affil.join(",")) }
    for a in authors {
      let url = "https://orcid.org/" + a.orcid
      item({
        a.name
        marks(a)
        if a.orcid != "" { linebreak(); h(INDENT); orcid-mark; h(0.4em); box(link(url)) }
      })
    }
    v(0.5em)
    for a in affiliations { item[#super(a.mark)#a.text] }
    if correspondence != none { item[#label-text[Corresponding author:] #correspondence] }
    if cite-as != none { item[#label-text[Cite as:] #cite-as] }
  }

  // The last page: build-pdf.py names the reference that opens the right-hand column.
  let split = sys.inputs.at("colbreak", default: none)
  show: body => if split == none { body } else {
    show label(split): it => { colbreak(); it }
    body
  }

  // The title block, across both columns. Each part appears only if the paper has it.
  let title-block = {
    set par(justify: false, first-line-indent: 0pt)
    block(text(font: sans, size: 20pt, weight: "bold", hyphenate: false, tracking: -0.01em, title))
    if authors.len() > 0 {
      v(10pt)
      let names = authors.map(a => box(a.name))
      text(size: 12pt, if names.len() <= 2 { names.join([ and ]) }
        else { names.slice(0, -1).join([, ]) + [, and ] + names.last() })
    }
    v(1em)
    if key-points.len() > 0 {
      block(width: 100%, fill: tint, inset: (x: 1em, y: 0.9em), radius: 2pt, {
        label-text(key-points-title)
        v(0.15em)
        set par(justify: true)
        enum(..key-points, spacing: LEADING, indent: 0pt, body-indent: 0.6em)
      })
      v(0.7em)
    }
    let keyword-line = { label-text[Keywords: ]; keywords.join(", ") }
    if abstract.len() > 0 {
      block(width: 100%, stroke: 0.6pt + accent, inset: (x: 1em, y: 0.9em), radius: 2pt, {
        label-text[Abstract]
        v(0.15em)
        set par(justify: true)
        for (i, part) in abstract.enumerate() {
          if i > 0 { v(0.35 * BODY-SIZE) }
          par({
            if part.label != [] { label-text(fill: luma(20%))[#part.label: ] }
            part.text
          })
        }
        if keywords.len() > 0 { v(0.5 * BODY-SIZE); keyword-line }
      })
    } else if keywords.len() > 0 {
      keyword-line
    }
  }
  context {
    let height = measure(block(width: TEXT-WIDTH, title-block)).height
    let clearance = calc.ceil((height + 1.6 * BODY-SIZE) / pitch()) * pitch() - height
    place(top, float: true, scope: "parent", clearance: clearance, title-block)
  }

  // The large first letter, three lines deep. Defined here for its colour.
  show <first-letter>: it => dropcap(height: 3, gap: 0.15em, font: serif, fill: accent, it.body)

  // For build-pdf.py, so that the page is described in one place.
  [#metadata((top: MARGIN.top.pt(), height: TEXT-HEIGHT.pt(), middle: PAGE-WIDTH.pt() / 2))<page-box>]
  doc
}

#let first-letter(body) = [#block(body)<first-letter>]
