#!/usr/bin/env python3
"""Build, test, benchmark and plot RouteOpt with one command.

    python reproduce.py            full study (several minutes) -> reproduced/
    python reproduce.py --quick    small sizes, a few seconds   -> reproduced-quick/
    python reproduce.py --test     build and run the tests only

The published data in results/ is never overwritten. After a full run the
deterministic (quality) files are compared with it byte for byte.
"""
import argparse
import json
import os
import platform
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent
BUILD = ROOT / "build"
FLAGS = ["-std=c++20", "-O2", "-Wall", "-Wextra"]
CORE = ["tsp", "brute_force", "held_karp", "double_tree", "nearest_neighbor", "two_opt",
        "lower_bound", "instances"]
PROGRAMS = {
    "routeopt": ["src/memory_tracker.cpp", "src/main.cpp"],
    "bench": ["src/memory_tracker.cpp", "src/bench.cpp"],
    "test_solvers": ["tests/test_solvers.cpp"],
}
METRIC = ["uniform", "clustered", "grid"]
EXPERIMENTS = {
    **{f"e2_small_{f}": ["small", f] for f in METRIC + ["random-nonmetric"]},
    **{f"e3_large_{f}": ["large", f] for f in METRIC},
    "e4_trap": ["trap"],
    "e5_budget": ["budget"],
}

# Tells glibc's malloc to reuse large blocks instead of mapping them anew (ignored elsewhere).
KEEP_MEMORY = ("glibc.malloc.mmap_threshold=4294967296:"
               "glibc.malloc.trim_threshold=8589934592")


def executable(name):
    return BUILD / (name + (".exe" if os.name == "nt" else ""))


def run(command, **options):
    return subprocess.run([str(part) for part in command], cwd=ROOT, check=True, **options)


def find_compiler():
    for candidate in filter(None, [os.environ.get("CXX"), "g++", "clang++"]):
        if shutil.which(candidate):
            return candidate
    sys.exit("No C++20 compiler found. Install g++ 10+ or clang++ 12+, or set CXX.")


def build(compiler):
    BUILD.mkdir(exist_ok=True)
    core = [f"src/{name}.cpp" for name in CORE]
    with ThreadPoolExecutor(max_workers=2) as pool:
        list(pool.map(lambda item: run([compiler, *FLAGS, *core, *item[1], "-o",
                                        executable(item[0])]), PROGRAMS.items()))


def test():
    run([executable("test_solvers"), ROOT / "tests" / "data"])
    run([sys.executable, "tests/test_cli.py", executable("routeopt")])


def describe_machine(compiler):
    cpu, memory = platform.processor(), None
    try:
        lines = Path("/proc/cpuinfo").read_text().splitlines()
        cpu = next(l.split(":", 1)[1].strip() for l in lines if l.startswith("model name"))
        memory = round(os.sysconf("SC_PAGE_SIZE") * os.sysconf("SC_PHYS_PAGES") / 2**30, 1)
    except (OSError, StopIteration, ValueError, AttributeError):
        pass  # Not Linux: record what the platform module offers.
    version = subprocess.run([compiler, "--version"], capture_output=True, text=True).stdout
    return {
        "date_utc": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "cpu": cpu, "logical_cpus": os.cpu_count(), "ram_gib": memory,
        "os": platform.platform(), "compiler": version.splitlines()[0], "flags": " ".join(FLAGS),
        "python": platform.python_version(),
        "timed_region": "solver call only, std::chrono::steady_clock; instance generation, "
                        "validation, output and plotting are excluded",
        "time_limit_s": 10, "memory_limit_bytes": 2**30,
    }


def benchmark(out, compiler, quick):
    raw = out / "raw"
    raw.mkdir(parents=True, exist_ok=True)
    (out / "environment.json").write_text(json.dumps(describe_machine(compiler), indent=2) + "\n")

    def experiment(item, **options):
        name, arguments = item
        with open(raw / f"{name}.csv", "w", newline="") as file:
            run([executable("bench"), *arguments, *(["--quick"] if quick else [])], stdout=file,
                **options)
        print(f"  finished {name}", flush=True)

    print("E1 timing (runs alone so that nothing disturbs the clock)", flush=True)
    experiment(("e1_timing", ["timing"]))
    print("P1 post hoc: Held-Karp with and without fresh memory mappings", flush=True)
    experiment(("p1_repeat_default", ["repeat"]))
    experiment(("p1_repeat_no_mmap", ["repeat"]), env={**os.environ, "GLIBC_TUNABLES": KEEP_MEMORY})
    print("E2-E5 quality (deterministic, so they may run in parallel)", flush=True)
    with ThreadPoolExecutor(max_workers=min(4, os.cpu_count() or 1)) as pool:
        list(pool.map(experiment, EXPERIMENTS.items()))


def compare_with_published(out):
    def text(folder, name):
        return (folder / "raw" / f"{name}.csv").read_text().splitlines()

    published = ROOT / "results"
    if not (published / "raw").exists() or out == published:
        return
    different = [name for name in EXPERIMENTS if text(out, name) != text(published, name)]
    print("Quality data identical to results/." if not different
          else f"Quality data differs from results/: {', '.join(different)}")


def main():
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--quick", action="store_true")
    parser.add_argument("--test", action="store_true")
    parser.add_argument("--out", type=Path, help="output folder")
    options = parser.parse_args()

    compiler = find_compiler()
    build(compiler)
    test()
    if options.test:
        return
    out = (options.out or ROOT / ("reproduced-quick" if options.quick else "reproduced")).resolve()
    benchmark(out, compiler, options.quick)
    run([sys.executable, "scripts/analyze.py", out])
    if not options.quick:
        compare_with_published(out)
    print(f"Done: {out}")


if __name__ == "__main__":
    main()
