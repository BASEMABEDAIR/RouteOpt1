#import "style.typ": *
// Build: python report/build.py --name "..." --id "..." --email "..."
#let missing(what) = text(fill: rgb("#b3261e"))[\[#what\]]
#let input(key, what) = { let v = sys.inputs.at(key, default: ""); if v == "" { missing(what) } else { v } }

#set document(title: "RouteOpt: Exact, Approximation and Heuristic Algorithms for the TSP")
#set page(paper: "a4", margin: (x: 2.2cm, y: 2.1cm), numbering: "1",
  header: context if counter(page).get().first() > 1 { set text(8pt, fill: luma(90)); [RouteOpt #h(1fr) CS612 Advanced Algorithms, Fall 2026] })
#set text(font: "Libertinus Serif", size: 10.5pt, lang: "en")
#set par(justify: true, leading: 0.62em, spacing: 0.85em)
#set heading(numbering: "1.1")
#show heading: set text(fill: accent)
#show heading.where(level: 1): it => block(above: 1.5em, below: 0.8em, text(14pt, it))
#show heading.where(level: 2): it => block(above: 1.2em, below: 0.7em, text(11.5pt, it))
#show raw: set text(font: "DejaVu Sans Mono", size: 8.4pt)
#set table(stroke: none, inset: (x: 5pt, y: 3.6pt), align: left)
#show table: set text(9.2pt)
#show table: set par(justify: false)
#set table.hline(stroke: 0.5pt)
#show table.cell.where(y: 0): strong
#show table: it => block(stroke: (top: 0.9pt + accent, bottom: 0.9pt + accent), it)
#show figure.caption: set text(9pt)
#show figure.where(kind: table): set figure.caption(position: top)
#show figure: set block(above: 1.2em, below: 1.2em)
#show link: set text(fill: accent)

#align(center)[
  #text(9.5pt)[Cairo University, Faculty of Computers and AI \ CS612 Advanced Algorithms, MSc, Fall 2026. Topic T5]
  #v(4pt)
  #text(19pt, weight: "bold", fill: accent)[RouteOpt] \
  #text(13pt)[Exact, approximation and heuristic algorithms for the Travelling Salesman Problem]
  #v(4pt)
  #input("name", "full name") #h(1em) Student ID #input("id", "student ID") #h(1em) #input("email", "university email")
]
#v(4pt)
#block(inset: (x: 1cm))[
  #set text(9.8pt)
  *Abstract.* Four TSP algorithms are implemented in C++, proved correct, and measured under a fixed protocol with hypotheses written down before the runs. Held–Karp solves 23 locations in 1.06 s and is then stopped by a 1 GiB memory limit rather than by time; brute force already fails a 10 s limit at 13. Beyond that size, nearest neighbor and the MST double-tree answer in milliseconds. The double-tree carries a proof of at most twice the optimum and never exceeded 1.57 on 600 metric instances with known optimum, yet nearest neighbor, which has no such proof, gave shorter tours in every metric family tested. Without the triangle inequality the double-tree guarantee fails completely: on an engineered family its ratio grows linearly with one edge cost, to more than 4,000. Two of the six hypotheses were refuted and are reported as such.
]

#include "theory.typ"

= Hypotheses <hyp>

The six hypotheses in @hyptable, with their refutation rules, were committed to the repository before the benchmark program was run on the experiment seeds (`hypotheses/HYPOTHESES.md`, first commit). Only unit tests and one small command-line check had been run by then. The verdicts are computed by `scripts/analyze.py`, which applies the rules literally. "CI" is a 95% percentile-bootstrap interval over independent instances.

#figure(
  caption: [Pre-registered hypotheses, refutation conditions and outcome.],
  table(
    columns: (auto, 1fr, 1fr, auto),
    table.header[][Hypothesis][Refuted if][Outcome],
    [H1], [Measured time follows the derived bounds.], [Slope of $log_2(T\/n^2)$ against $n$ for Held–Karp outside $[0.9, 1.1]$; brute-force growth more than 25% from $n-1$; log–log slope of a polynomial method outside $[1.8, 2.2]$.], verdict(true),
    table.hline(stroke: 0.3pt + luma(200)),
    [H2], [Memory, not time, stops Held–Karp first.], [The first failure is a timeout.], verdict(true),
    table.hline(stroke: 0.3pt + luma(200)),
    [H3], [Double-tree stays within 2 OPT on metric input, yet nearest neighbor gives shorter tours.], [Any ratio above 2, or any of six CIs of the paired difference (3 families, $n = 20$ and $1000$) not above 0.], verdict(true),
    table.hline(stroke: 0.3pt + luma(200)),
    [H4], [Clustering hurts nearest neighbor.], [CI of the median ratio difference, clustered minus uniform at $n = 20$, not above 0.], verdict(false),
    table.hline(stroke: 0.3pt + luma(200)),
    [H5], [On trap instances the double-tree ratio grows linearly in the penalty $M$.], [Log–log slope outside $[0.9, 1.1]$, or no ratio above 2.], verdict(true),
    table.hline(stroke: 0.3pt + luma(200)),
    [H6], [2-opt brings either start within 10% of the lower bound, and the start stops mattering.], [A median ratio above 1.10, or a CI of the difference between starts outside $plus.minus 0.02$.], verdict(false),
  ),
) <hyptable>

= Experimental method <method>

== Instances

All generators are seeded and use only integer arithmetic after drawing, so the same seed gives the same matrix on every platform.

- *Uniform* (metric): distinct integer points in a $10^6 times 10^6$ square, Euclidean distance *rounded up*. Rounding up preserves the triangle inequality, since $ceil(a) + ceil(b) >= ceil(a+b) >= ceil(c)$ when $a + b >= c$; rounding to nearest does not.
- *Clustered* (metric): $ceil(sqrt(n))$ random centres with bell-shaped offsets of at most 6% of the side, same distance.
- *Grid* (metric): distinct cells of a half-full square lattice, Manhattan distance, which creates many ties.
- *Random non-metric*: independent uniform weights in $[1, 10^6]$; a triangle is broken deliberately if a small matrix happens to be metric.
- *Trap* (non-metric for $M > 2$): depot edges cost 1; a hidden path through the customers in random order has edges of cost 2; every other edge costs $M$. Any tour uses exactly two depot edges and $n-2$ other edges, each costing at least 2, and the hidden path attains this, so $"OPT" = 2n - 2$ exactly.

== Protocol

#figure(
  caption: [Experiments. "Runs" are timed measurements; quality results are deterministic, so they are replicated over instances instead.],
  table(
    columns: (auto, 1fr, auto, auto),
    table.header[][Purpose and sizes][Instances][Runs],
    [E1], [Runtime and memory, uniform. Brute force $n = 4..14$; Held–Karp $4..24$; polynomial methods $10..4000$], [5 per size], [5 per instance; 1 at the two probe sizes],
    [E2], [Ratio to the optimum: 4 families, $n = 8, 12, 16, 20$], [50 per cell], [–],
    [E3], [Ratio to the 1-tree bound: 3 metric families, $n = 50..2000$], [10 per cell], [–],
    [E4], [Trap, $n = 16$, $M = 2..10,000$], [20 per $M$], [–],
    [E5], [2-opt budget of 0, 1, 2, 4, 8 sweeps and to a local optimum, uniform, $n = 500$], [20], [–],
  ),
)

*Timing.* The timed region is the solver call only, measured with `steady_clock`; generating, validating, printing and plotting are outside it. Each measurement follows an untimed warm-up call (on a smaller instance when $n > 10$ for brute force or $n > 16$ for Held–Karp). Calls shorter than 2 ms are looped to at least about 2 ms and divided. The order of all E1 runs is shuffled with a fixed seed, and E1 runs alone on the machine. Points in the plots are medians and bands are interquartile ranges, over 25 runs in E1 and over instances elsewhere.

*Memory.* The program replaces `operator new` and reports the peak number of live heap bytes during the call, without the input matrix.

*Limits.* 10 s of wall time and 1 GiB of solver memory per call. Runs that hit a limit are recorded with their status, never dropped.

*Machine.* Virtual machine with 4 cores of an Intel Xeon at 2.10 GHz, 15.7 GiB RAM, Ubuntu 24.04 (Linux 6.18), g++ 13.3.0 with `-std=c++20 -O2`. The processor model is as reported by the hypervisor.

== Validation of results

Every tour is checked to be a permutation starting at the depot and is re-priced by an independent function before its cost is reported. The test suite makes 17,114 checks. It compares Held–Karp with brute force on 825 instances from all five families ($n <= 9$), checks $c <= 2 w("MST")$ on 150 metric instances, checks $"LB" <= "OPT"$, reproduces the published optima of the TSPLIB instances gr17 (2085) and gr21 (2707) @tsplib, and covers $n = 1, 2, 3$, ties, zero distances, malformed input, timeouts and the memory limit. The suite also passes under the address and undefined-behaviour sanitizers.

= Results <results>

== Scalability (H1, H2)

#figure(image("../results/figures/fig1_runtime.pdf", width: 100%), caption: [E1. Median time per solve; interquartile bands are narrower than the markers. All 25 brute-force runs at $n = 13$ and all 5 at $n = 14$ hit the 10 s limit.]) <figtime>

*Brute force* grows by factors of 11.1, 11.0 and 11.7 at $n = 10, 11, 12$, close to the factor $n$ of $Theta(n!)$. It takes 1.40 s at $n = 12$ and times out at 13. The plan was to use the ratio at $n = 13$ as well; since every run there timed out, that part of H1 is untested. Extrapolating by $20!\/12!$, $n = 20$ would need more than 200 years.

*Held–Karp* solves $n = 12$ in 86 µs, some 16,000 times faster than brute force, and $n = 23$ in 1.06 s. The fitted slope of $log_2(T\/n^2)$ is 1.092, inside the pre-registered interval but close to its edge. The post hoc test below explains part of the excess.

*Polynomial methods* have log–log slopes of 1.95 (double-tree) and 2.15 (nearest neighbor) between $n = 500$ and $4000$. At $n = 4000$ they take 50 ms and 24 ms. The excess over 2 for nearest neighbor is consistent with the matrix growing from 2 MB to 128 MB and leaving the faster caches; this was not tested separately.

#figure(placement: auto, image("../results/figures/fig2_memory.pdf", width: 100%), caption: [E1. Peak solver heap. The dotted line is the input matrix, which all methods share and which is not included in the other curves.]) <figmem>

*Memory* is what ends Held–Karp (@figmem). Its table occupies 738 MB at $n = 23$, exactly $8 dot 22 dot 2^22$ bytes plus 192. At $n = 24$ it would need 1.54 GB, so all five runs reported `memory_limit`, at a size where the time trend predicts only about 2.3 s. H2 is supported for these limits; it depends on them, because a much larger memory budget would eventually make time the constraint. For the polynomial methods the input matrix dominates: 128 MB at $n = 4000$ against at most 153 KB of working memory.

=== Post hoc: a jump at $n = 19$

Dividing time by the exact number of transitions $m(m-1)2^(m-2)$ should give a constant. It gives about 1.5 ns for $n = 12$ to $16$ and about 2.1 ns from $n = 19$. The table passes 32 MiB between $n = 18$ and $n = 19$, which is the size above which glibc's `malloc` always requests fresh pages from the operating system, paying for a page fault on first touch of each page. To test this explanation, Held–Karp was rerun with the allocator told to reuse large blocks.

#figure(
  caption: [Post hoc P1: median nanoseconds per Held–Karp transition, 10 calls each.],
  table(columns: 7, align: (left, ..(right,) * 6),
    table.header[Allocator][$n=16$][17][18][19][20][21],
    [Default], [1.46], [1.49], [1.46], [1.98], [2.04], [2.10],
    [Reusing large blocks], [1.50], [1.47], [1.45], [1.47], [1.56], [1.68]),
)

The jump disappears, which supports the explanation. It is a constant-factor effect of the platform and not a flaw in the bound, and it accounts for part of the slope above 1. The remaining slow rise from $n = 20$ suggests growing cache pressure.

== Solution quality on metric instances (H3, H4)

#figure(placement: auto, image("../results/figures/fig3_quality_metric.pdf", width: 100%), caption: [Top: E2, ratio to the known optimum, 50 instances per point. Bottom: E3, ratio to the certified lower bound, 10 instances per point, which over-estimates the true ratio. Bands are interquartile ranges. The two rows have different vertical scales.]) <figq>

*The guarantee holds with room to spare.* Over 600 metric instances with known optimum the worst double-tree ratio is 1.5625 (grid, $n = 20$), against a proven limit of $2 - 2\/20 = 1.9$. No instance violated the bound.

*The method without a guarantee is better in practice.* The paired difference double-tree minus nearest neighbor is positive in all six pre-registered comparisons. H3 is supported.

#figure(
  caption: [H3: median ratios, and median paired difference (double-tree minus nearest neighbor) with 95% CI. Reference: optimum at $n=20$, lower bound at $n=1000$.],
  table(columns: (auto, auto, auto, auto, 1fr), align: (left, right, right, right, left),
    table.header[Family][$n$][Double-tree][Nearest n.][Paired difference],
    [Uniform], [20], [1.273], [1.187], [0.066  \[0.038, 0.106\]],
    [Clustered], [20], [1.147], [1.051], [0.059  \[0.033, 0.100\]],
    [Grid], [20], [1.353], [1.188], [0.138  \[0.118, 0.176\]],
    [Uniform], [1000], [1.415], [1.254], [0.169  \[0.141, 0.180\]],
    [Clustered], [1000], [1.433], [1.384], [0.056  \[0.050, 0.085\]],
    [Grid], [1000], [1.488], [1.317], [0.173  \[0.136, 0.199\]]),
)

A likely reason is that the double-tree pays for almost every tree edge twice and recovers only what shortcuts save, while nearest neighbor mostly uses short edges and pays for a few long ones. The advantage is in the median, not in every case: at $n = 20$ the worst grid ratio is 1.67 for nearest neighbor against 1.56 for the double-tree. That is what a guarantee buys, namely protection from the worst case and not a better typical case.

*H4 is refuted, in the opposite direction.* At $n = 20$ the median nearest-neighbor ratio on clustered instances is 0.136 _lower_ than on uniform ones (CI $[-0.183, -0.072]$). With $ceil(sqrt(20)) = 5$ clusters of about four points, most of the tour length lies between clusters, where there are few choices to get wrong.

*Post hoc*, the sign reverses with size. The clustered-minus-uniform difference is not distinguishable from zero for $n = 50$ to $200$, and is $+0.093$ $[0.063, 0.133]$ at $n = 500$, $+0.130$ $[0.081, 0.157]$ at $1000$ and $+0.073$ $[0.048, 0.103]$ at $2000$. So the original intuition appears to hold only for large instances. This was found after looking at the data, uses a lower bound instead of the optimum, and should be confirmed on new seeds before being relied on.

*How tight is the lower bound?* On the 800 E2 instances, where the optimum is known, LB/OPT has median 1.000 and minimum 0.923, and it is below 0.99 on 3.9% of them. This cannot be verified for large $n$, but it suggests that the lower row of @figq is not dominated by a loose bound.

== Dropping the triangle inequality (H5) <trapsec>

#figure(image("../results/figures/fig4_nonmetric.pdf", width: 100%), caption: [Non-metric instances. Left: E2, independent random weights. Right: E4, trap instances with growing penalty; the bound of 2 applies only at $M = 2$.]) <fignon>

On *random* non-metric matrices the double-tree ratio grows with $n$ and passes 2 in the median from $n = 16$ (2.35, then 2.67 at $n = 20$; worst case 4.59). Nearest neighbor reaches 1.59.

On *trap* instances the failure can be derived. The star at the depot is the unique minimum spanning tree. Its preorder is $0, 1, 2, dots, n-1$, so the tour uses $n - 2$ edges between consecutive labels. If $k$ of them lie on the hidden path, the ratio is
$ (2 + 2k + M(n - 2 - k)) / (2n - 2), quad "with" EE[k] = (n-2) dot 2/(n-1) approx 1.87 "for" n = 16, $
that is, about $0.40 M$. The measured medians are 40.2, 400.2 and 4000.2 for $M = 100, 1000, 10000$, and the fitted slope is 0.999. No constant bounds the ratio, so H5 is supported. The step of the proof that fails is exactly the shortcut: replacing $1 + 1$ through the depot by a direct edge of cost $M$.

Nearest neighbor fails too, with ratios near $0.067 M$. It follows the hidden path until it reaches an end and must then jump, so it typically pays the penalty about twice instead of twelve times.

== Extension: 2-opt under a budget (H6)

#figure(image("../results/figures/fig5_two_opt.pdf", width: 68%), caption: [E5. Gap above the lower bound against the number of candidate moves priced; one sweep is $n(n-3)\/2 = 124,250$ evaluations.]) <figopt>

Two sweeps give most of the benefit: from nearest neighbor the median gap falls from 26.1% to 10.6%, and from the double-tree from 40.2% to 13.4%. At a local optimum, reached after a median of 5 and 6 sweeps, the gaps are 9.3% and 11.7%. *H6 is refuted* on both counts: the double-tree start stays above 10%, and the CI of the paired difference between starts is $[0.013, 0.030]$, not inside $plus.minus 0.02$. The better start remains better, so nearest neighbor followed by 2-opt is the preferable combination here.

= Interpretation <discussion>

#figure(
  caption: [Trade-off on uniform instances: median time, solver memory and cost ratio. At $n = 1000$ ratios are upper estimates (against the lower bound). Brute force at $n = 20$ is extrapolated.],
  table(columns: (1fr, auto, auto, auto, auto, auto, auto), align: (left, right, right, right, right, right, right),
    table.header[][$n = 20$ time][memory][ratio][$n = 1000$ time][memory][ratio],
    [Brute force], [> 200 years], [–], [1], [–], [–], [–],
    [Held–Karp], [94 ms], [79.7 MB], [1], [–], [–], [–],
    [Double-tree], [1.5 µs], [972 B], [1.273], [3.0 ms], [38 KB], [1.415],
    [Nearest neighbor], [0.5 µs], [340 B], [1.187], [1.1 ms], [11 KB], [1.254]),
) <trade>

*Answer to the research question.* On this machine an exact answer is practical up to 23 locations and is limited by memory. For a maintenance team with at most that many stops there is no reason to approximate. Beyond it, a polynomial method costs about 25% (nearest neighbor) to 42% (double-tree) in tour length on uniform instances of 1000 locations, and 32–49% on clustered and grid instances, and 2-opt reduces the uniform gap to about 9%. Nearest neighbor is the better default for typical cost; the double-tree is the right choice when a certified worst case is required. That certificate depends entirely on the triangle inequality, so the program tests the inequality and withdraws the claim when it fails.

*Other changed assumptions.* If distances were _asymmetric_ (one-way streets), brute force, Held–Karp and nearest neighbor would remain correct as written, because each reads $d(i,j)$ in the direction of travel; only the input check would change. The double-tree, 2-opt and the 1-tree bound would not: they rely on undirected edges or on reversing a segment for free. If a road network violates the triangle inequality only because direct roads are slow, and revisiting a location is allowed, replacing $d$ by shortest-path distances restores it.

= Limitations and threats to validity <limits>

- *One machine, virtualized.* Absolute times will differ elsewhere, and neighbours on the host can add noise. Medians, a shuffled order and narrow interquartile ranges reduce this risk but do not remove it. The allocator effect above is specific to glibc.
- *Runtime was measured on uniform instances only.* The operation counts of the four core algorithms do not depend on the distances, but branch behaviour could.
- *Large instances have no known optimum.* E3 and E5 ratios are upper estimates.
- *Synthetic data.* Conclusions about families apply to these generators, for example to $ceil(sqrt(n))$ clusters. Real road networks were not tested.
- *Fixed limits.* The threshold of 23 follows from 1 GiB and 8-byte entries. With 4-byte costs the table would halve, which gains one location.
- *Fixed start.* Nearest neighbor starts at the depot only. Trying every start would cost $Theta(n^3)$ and would improve it.
- *Multiple comparisons.* H3 requires all six intervals to exclude 0, which is conservative; the post hoc intervals are exploratory and not corrected.

= Reproducibility

`python reproduce.py` builds the programs, runs all tests, regenerates every raw CSV file, evaluates the hypotheses and redraws every figure in about 10 minutes. It then checks that the quality data matches the published files; timings differ by nature. Seeds are constants in `src/bench.cpp`. `results/environment.json` records the machine. The input and output formats and exit codes are documented in `README.md`. Solvers use only standard C++ library containers and utilities; NumPy and Matplotlib are used for analysis.

= AI-use statement <ai>

Claude (Anthropic), an AI assistant, was used extensively in this project. Working from the course brief, it drafted the source code, tests, hypotheses, experiment design, analysis, this report and an outline script for the video, and it ran the experiments reported here. The measurements are actual program output and were not edited. The references were supplied by the assistant.

#input("aistatement", "Student to complete before submitting: what you checked, changed, re-derived or re-ran yourself, and which decisions are your own")

#bibliography("refs.yml", style: "ieee", title: "References")

#pagebreak()
#counter(heading).update(0)
#set heading(numbering: "A.1", supplement: "Appendix")

= Repository map and data dictionary

#table(columns: (auto, 1fr),
  table.header[Path][Content],
  [`src/`], [One file per algorithm, generators, command line (`main.cpp`), benchmark driver (`bench.cpp`)],
  [`tests/`], [C++ unit and property tests, command-line tests, TSPLIB instances],
  [`hypotheses/HYPOTHESES.md`], [Hypotheses and refutation rules, committed before the runs],
  [`results/raw/e1_timing.csv`], [One row per timed run: order, algorithm, n, seed, repetition, status, seconds, loops, solver and matrix bytes, cost],
  [`results/raw/e2_*`, `e3_*`, `e4_*`], [One row per instance and algorithm: cost, reference, and whether it is an optimum or a lower bound],
  [`results/raw/e5_budget.csv`], [One row per instance, start and budget: evaluations, cost, lower bound],
  [`results/raw/p1_*`], [Post hoc allocator test],
  [`results/summary/`], [Medians, quartiles and hypothesis statistics computed by `scripts/analyze.py`],
)

= Runtime data

IQR is the interquartile range as a percentage of the median. Bytes are the median peak solver heap.

#let rows = csv("../results/summary/timing.csv", row-type: dictionary)
#let sec(s) = if s == "" [–] else { let v = float(s); if v < 1e-6 [#calc.round(v * 1e9, digits: 0) ns] else if v < 1e-3 [#calc.round(v * 1e6, digits: 2) µs] else if v < 1 [#calc.round(v * 1e3, digits: 2) ms] else [#calc.round(v, digits: 3) s] }
#show table: set text(7.6pt)
#show table: set table(inset: (x: 4pt, y: 1.9pt))
#block(height: 9cm, columns(2, gutter: 14pt)[
  #table(columns: (auto, auto, auto, 1fr, auto), align: (left, right, right, right, right),
    table.header[Algorithm][$n$][Median][IQR][Bytes],
    ..rows.map(r => (r.algorithm, r.n,
      if r.timeouts != "0" [timeout] else if r.memory_limit != "0" [mem. limit] else { sec(r.seconds_median) },
      if r.seconds_q1 == "" [–] else [#calc.round(100 * (float(r.seconds_q3) - float(r.seconds_q1)) / float(r.seconds_median), digits: 1)%],
      if r.solver_bytes_median == "" [–] else { r.solver_bytes_median })).flatten())
])
