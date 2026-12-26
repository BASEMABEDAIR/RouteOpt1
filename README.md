# RouteOpt

Exact, approximation and heuristic algorithms for the symmetric Travelling
Salesman Problem. CS612 Advanced Algorithms, Cairo University, Fall 2026, topic T5.

| Algorithm | Source | Time | Extra space | Guarantee |
|---|---|---|---|---|
| Brute force | `src/brute_force.cpp` | Θ(n!) | Θ(n) | optimal |
| Held–Karp | `src/held_karp.cpp` | Θ(n² 2ⁿ) | Θ(n 2ⁿ) | optimal |
| MST double-tree | `src/double_tree.cpp` | Θ(n²) | Θ(n) | ≤ 2 OPT if metric |
| Nearest neighbor | `src/nearest_neighbor.cpp` | Θ(n²) | Θ(n) | none |
| 2-opt (optional extension) | `src/two_opt.cpp` | budgeted | Θ(n) | never worse than its start |

## Reproduce everything

Requirements: a C++20 compiler (g++ 10+ or clang++ 12+), Python 3.11+, and
`pip install -r requirements.txt` (NumPy, Matplotlib).

```
python reproduce.py
```

This one command builds the programs, runs all tests, regenerates every raw CSV
file, evaluates the hypotheses and draws every figure into `reproduced/`. The
published data in `results/` is left untouched. At the end the script checks
that the quality data is identical to `results/raw`; timings naturally differ.

| Command | Purpose | Duration |
|---|---|---|
| `python reproduce.py --test` | build and run the tests | under 1 minute |
| `python reproduce.py --quick` | the whole pipeline on small sizes | under 1 minute |
| `python reproduce.py` | the full study | about 10 minutes |

Full mode needs about 1 GiB of free memory. Set `CXX` to choose a compiler. On
Windows, use MinGW-w64 g++ (for example from MSYS2) or WSL.

## Command line

```
build/routeopt gen   --family uniform --n 12 --seed 7 > instance.txt
build/routeopt check --input instance.txt
build/routeopt solve --algo held-karp --input instance.txt
```

`solve` options: `--algo` (`brute-force`, `held-karp`, `double-tree`,
`nearest-neighbor`, `two-opt`), `--input FILE` (`-` for standard input),
`--time-limit SEC` (default 10), `--memory-limit-mb MB` (default 1024),
`--require-metric yes` (reject input that violates the triangle inequality).
`gen` families: `uniform`, `clustered`, `grid`, `random-nonmetric`, `trap`
(`--penalty M`).

**Input.** Plain text: optional `#` comments, then `n`, then `n*n` integers in
row-major order. The matrix must be symmetric and nonnegative with a zero
diagonal. Location 0 is the depot. See `examples/`.

**Output.** One JSON object on standard output:

```json
{"status": "ok", "algorithm": "held-karp", "n": 4, "metric": true, "guarantee": "optimal",
 "cost": 4, "tour": [0, 3, 2, 1, 0], "seconds": 1.1e-06, "solver_bytes": 220, "matrix_bytes": 128}
```

| Exit code | `status` | Meaning |
|---|---|---|
| 0 | `ok` | tour found, validated and re-priced |
| 2 | – | usage error (message on standard error) |
| 3 | `invalid_input` | malformed, asymmetric, negative, or non-metric when metric is required |
| 4 | `timeout` | time limit reached |
| 5 | `memory_limit` | the Held–Karp table would exceed the memory limit |

## Layout

```
src/          solvers, instance generators, CLI (main.cpp), benchmark driver (bench.cpp)
tests/        C++ unit and property tests, CLI tests, TSPLIB instances gr17 and gr21
hypotheses/   hypotheses and refutation rules, committed before the experiments
scripts/      analysis and plots
results/      published run: environment.json, raw/, summary/, figures/
report/       report source (Typst) and build script
examples/     small instances for the command line
```

Seeds: all are constants in `src/bench.cpp` (1001–1005 timing, 2001–2050 small,
3001–3010 large, 4001–4020 trap, 5001–5020 2-opt, 612 run order).

## Sources and declarations

- Library use: C++ standard library containers and algorithms; NumPy and
  Matplotlib for analysis only. All solvers are implemented in this repository.
- `tests/data/gr17.tsp` and `gr21.tsp` come from TSPLIB (Reinelt, 1991); their
  published optima are 2085 and 2707.
- AI use is declared in the report.
