#import "style.typ": *

= Problem and research question <problem>

A maintenance team leaves a depot, visits every location once and returns, at minimum total travel cost. This is the symmetric Travelling Salesman Problem (TSP).

*Input.* A number of locations $n >= 1$ and an $n times n$ integer matrix $d$ with $d(i,i) = 0$, $d(i,j) = d(j,i) >= 0$. Vertex $0$ is the depot.
*Output.* A permutation $tau = (0, tau_1, dots, tau_(n-1))$ minimizing
$ c(tau) = sum_(k=0)^(n-2) d(tau_k, tau_(k+1)) + d(tau_(n-1), 0). $

*Metric case.* Locations are distinct, so $d(i,j) > 0$ for $i != j$, and $d(i,k) <= d(i,j) + d(j,k)$ for all $i,j,k$. The program checks this in $O(n^3)$ and withdraws the approximation guarantee when it fails.

*Size and cost model.* Time and space are functions of $n$ in the word-RAM model with unit-cost arithmetic on 64-bit integers. The distance matrix takes $Theta(n^2)$ time and space to build and store ($8n^2$ bytes); it is an input shared by all solvers, so every bound below and every memory measurement *excludes* it. Costs are integers, so optimality comparisons are exact.

*Research question.* On one machine, up to what size is an exact answer practical, what does a fast polynomial method cost in tour quality beyond that size, and does the answer survive when the triangle inequality fails?

TSP is NP-hard, so no polynomial exact algorithm is expected; for general non-metric costs, even a constant-factor polynomial approximation would imply P = NP @sahni. The four required methods therefore sample the trade-off deliberately: a trivially correct oracle, the best classical exact bound, a method with a proof, and a method without one. @overview summarizes what is derived in @algorithms.

#figure(
  caption: [Bounds derived in this report. Space excludes the $Theta(n^2)$ input matrix.],
  table(
    columns: (auto, auto, auto, 1fr),
    table.header[Method][Time][Extra space][Guarantee],
    [Brute force], [$Theta(n!)$, every input], [$Theta(n)$], [Optimal],
    [Held–Karp], [$Theta(n^2 2^n)$, every input], [$Theta(n 2^n)$], [Optimal],
    [Double-tree], [$Theta(n^2)$, every input], [$Theta(n)$], [$<= (2 - 2\/n) dot "OPT"$ if metric; none otherwise],
    [Nearest neighbor], [$Theta(n^2)$, every input], [$Theta(n)$], [No constant factor, even if metric],
    [2-opt (extension)], [$O(n^2)$ evaluations per sweep; sweeps not polynomially bounded], [$Theta(n)$], [Never worse than its start],
  ),
) <overview>

= Algorithms, correctness and complexity <algorithms>

All bounds are deterministic. None of the four core algorithms uses randomness, and the control flow of each depends on $n$ rather than on the distances (apart from which updates happen inside a scan), so worst case and best case have the same order. Randomness enters only through the instance generators.

== Brute-force enumeration

Fixing the depot in first position removes the $n$ rotations of each tour. The recursion extends a partial tour by every unused vertex.

#algo[
```
EXTEND(path, partial):                     # initially path = (0), partial = 0
  if |path| = n:
      if partial + d(last, 0) < best: best <- partial + d(last, 0); save path
      return
  for each vertex v not in path:
      EXTEND(path + v, partial + d(last, v))
```
]

*Correctness.* By induction on the depth $k$, the calls at depth $k$ have as `path` exactly the ordered selections of $k$ distinct vertices beginning with 0, once each, and `partial` is the cost of the edges in `path`. At depth $n$ these are all closed tours, each priced with its return leg, and the minimum is kept. #qed

*Complexity.* There are $(n-1)!$ leaves. Each of the $(n-1)!$ calls one level above the leaves scans $n$ candidates, and the levels above shrink geometrically: there are fewer than $e (n-1)!$ calls in total. Time is $Theta(n dot (n-1)!) = Theta(n!)$. The recursion and its arrays take $Theta(n)$ space. No pruning is used, on purpose: the method is the oracle for the others, so it should be too simple to be wrong.

== Held–Karp dynamic programming

Let $C = {1, dots, n-1}$ and, for nonempty $S subset.eq C$ and $j in S$, let $D[S,j]$ be the cheapest cost of a path that starts at 0, visits exactly $S$, and ends at $j$ @heldkarp62.

#algo[
```
for S in increasing bitmask order, for each j in S:
    D[S, j] <- d(0, j)                                    if S = {j}
    D[S, j] <- min over i in S\{j} of D[S\{j}, i] + d(i, j)   otherwise
OPT <- min over j of D[C, j] + d(j, 0)
rebuild the tour backwards: at (S, j) find i with D[S\{j}, i] + d(i, j) = D[S, j]
```
]

*Correctness.* Induction on $|S|$. For $|S| = 1$ the only path is $0 -> j$. For $|S| > 1$, take an optimal path to $j$ through $S$ and let $i$ be the vertex before $j$. Its prefix is a path from 0 to $i$ visiting exactly $S without {j}$; if the prefix were not cheapest, replacing it would improve the whole path, a contradiction. So the prefix costs $D[S without {j}, i]$, and minimizing over $i$ gives $D[S,j]$. Removing a bit makes the mask numerically smaller, so increasing mask order computes every dependency first. Every tour is a path through $C$ ending at some $j$ plus the edge $(j,0)$, which gives the last line. In the reconstruction, equality is attained by at least one $i$ because the stored value is a minimum of exactly those terms. #qed

*Complexity.* With $m = n-1$ customers, the number of transitions is exactly
$ sum_(k=2)^m binom(m, k) k (k-1) = m(m-1) 2^(m-2) = Theta(n^2 2^n). $
The table has $m 2^m$ entries of 8 bytes, so space is $Theta(n 2^n)$. Reconstruction costs $O(n^2)$ and avoids a second table of predecessors. The program computes the table size before allocating and returns `memory_limit` when it does not fit.

== MST double-tree

#algo[
```
T <- minimum spanning tree of the complete graph (Prim, rooted at 0)
return the vertices of T in preorder, then return to 0
```
]

The usual description doubles each tree edge, takes an Euler tour of the multigraph and skips vertices already seen. The order of first visits in a depth-first Euler tour is the preorder of $T$, so the implementation outputs the preorder directly.

*Prim is correct* by the cut property: each step adds the cheapest edge crossing the cut (tree, rest), and such an edge belongs to some minimum spanning tree that contains the edges chosen so far.

*Theorem.* If $d$ is metric, the returned tour costs at most $(2 - 2\/n) dot "OPT"$ for $n >= 2$.

*Proof.* (1) Delete the most expensive edge of an optimal tour. It costs at least $"OPT"\/n$, and what remains is a spanning path, which is a spanning tree. Hence $w(T) <= (1 - 1\/n) dot "OPT"$. (2) The Euler tour of the doubled tree uses every tree edge exactly twice, so it costs $2w(T)$. (3) The preorder tour visits vertices in the order of their first appearance in the Euler tour. Each edge $(u,v)$ of the preorder tour replaces the stretch of the Euler tour between those first appearances, and by the triangle inequality, applied repeatedly along that stretch, $d(u,v)$ is at most its cost. The stretches are disjoint, so the tour costs at most $2w(T) <= (2 - 2\/n) dot "OPT"$. #qed

*Which conditions are used where.* Symmetry makes the undirected tree and doubling meaningful. The averaging in step 1 needs only the edge sum. Step 3 is the only place that needs the triangle inequality, and @trapsec shows an input family where dropping it destroys the bound.

*Complexity.* Array-based Prim performs $n$ rounds of two $n$-scans: $Theta(n^2)$, which is optimal for a dense matrix since every distance must be read. Preorder is $Theta(n)$. Extra space is $Theta(n)$.

== Nearest neighbor

#algo[
```
tour <- (0)
repeat n - 1 times: append the unvisited vertex closest to the last one
return to 0
```
]

*Correctness (feasibility only).* Each round appends one unvisited vertex, so after $n-1$ rounds each vertex appears exactly once and the final edge closes the tour. Ties go to the smallest index, which makes the result deterministic.

*Limitation.* Nothing bounds the late edges: the greedy choice can strand far-away vertices and pay for them at the end. For metric inputs the ratio is at most $1/2 ceil(log_2 n) + 1/2$, and there are metric families on which it grows proportionally to $log n$, so no constant factor exists @rosenkrantz. Without the triangle inequality it is unbounded (@trapsec).

*Complexity.* $n-1$ rounds of one $n$-scan: $Theta(n^2)$ time and $Theta(n)$ space.

== Supporting algorithms

*2-opt (optional extension).* Replace tour edges $(a,b), (c,e)$ by $(a,c), (b,e)$, reversing the segment between them, whenever this is cheaper @croes. The cost is a strictly decreasing nonnegative integer, so the search terminates and never returns a tour worse than its start. A sweep prices $n(n-3)\/2$ moves in $O(1)$ each; an accepted move costs $O(n)$ for the reversal. The number of sweeps has no polynomial worst-case bound @englert, which is why the experiment controls it with an explicit budget.

*1-tree lower bound.* For large $n$ the optimum is unknown, so ratios need a certified denominator. A _1-tree_ is a spanning tree on ${1, dots, n-1}$ plus two edges at vertex 0. Every tour is a 1-tree, so the cheapest 1-tree costs at most OPT. For any integer vector $pi$, replacing $d(i,j)$ by $d(i,j) + pi_i + pi_j$ raises every tour by exactly $2 sum_i pi_i$, hence
$ "LB"(pi) = min_("1-tree" X) lr([ sum_((i,j) in X) (d(i,j) + pi_i + pi_j) ]) - 2 sum_i pi_i <= "OPT". $
Subgradient ascent @heldkarp70 looks for a good $pi$ (300 iterations, $Theta(n^2)$ each). The bound is valid for _every_ $pi$ and is evaluated in integer arithmetic, so stopping early can only loosen it. Since $"LB" <= "OPT"$, a ratio to LB _over-estimates_ the true ratio.
