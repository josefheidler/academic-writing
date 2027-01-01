// Pandoc's template: it passes the fields that front.lua read to the design.
#let horizontalrule = line(start: (25%, 0%), end: (75%, 0%))
#let divider = horizontalrule

#import "article.typ": *

#show: article.with(
$if(accent)$
  accent: rgb("$accent$"),
$endif$
$if(kind)$
  kind: [$kind$],
$endif$
  title: [$title$],
  short-title: [$short-title$],
  lang: "$lang$",
  status: [$status$],
$if(doi-number)$
  doi: "$doi-number$",
$endif$
  authors: ($for(authors)$(name: [$authors.name$], orcid: "$authors.orcid$", affil: ($for(authors.affil)$[$authors.affil$], $endfor$)), $endfor$),
  affiliations: ($for(affiliations)$(mark: [$affiliations.mark$], text: [$affiliations.text$]), $endfor$),
$if(correspondence)$
  correspondence: [$correspondence$],
$endif$
$if(cite-as)$
  cite-as: [$cite-as$],
$endif$
$if(key-points)$
  key-points-title: [$key-points-title$],
$endif$
  key-points: ($for(key-points)$[$key-points$], $endfor$),
  abstract: ($for(abstract-parts)$(label: [$abstract-parts.label$], text: [$abstract-parts.text$]), $endfor$),
  keywords: ($for(keywords)$[$keywords$], $endfor$),
)

$body$
