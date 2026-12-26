#let accent = rgb("#1f4e79")
#let algo(body) = block(width: 100%, fill: rgb("#f5f7f9"), stroke: (left: 2pt + accent), inset: (x: 9pt, y: 7pt), radius: 1pt, breakable: false, {
  set text(size: 8.6pt); body })
#let qed = h(1fr) + sym.square
#let verdict(ok) = if ok [*Supported*] else [*Refuted*]
