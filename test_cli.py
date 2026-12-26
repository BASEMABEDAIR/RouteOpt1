"""End-to-end tests of the command line: JSON output, exit codes and error handling.

usage: python tests/test_cli.py PATH_TO_ROUTEOPT
"""
import json
import subprocess
import sys
import unittest

BINARY = ""
SQUARE = "4\n0 1 2 1\n1 0 1 2\n2 1 0 1\n1 2 1 0\n"
NONMETRIC = "3\n0 1 9\n1 0 1\n9 1 0\n"


def run(*arguments, stdin=""):
    done = subprocess.run([BINARY, *arguments], input=stdin, capture_output=True, text=True)
    return done.returncode, done.stdout


def solve(algorithm, text, *extra):
    code, output = run("solve", "--algo", algorithm, "--input", "-", *extra, stdin=text)
    return code, json.loads(output)


class CommandLine(unittest.TestCase):
    def test_every_algorithm_returns_a_closed_tour(self):
        for name in ("brute-force", "held-karp", "double-tree", "nearest-neighbor", "two-opt"):
            code, result = solve(name, SQUARE)
            self.assertEqual((code, result["status"]), (0, "ok"))
            self.assertEqual((result["tour"][0], result["tour"][-1]), (0, 0))
            self.assertEqual(sorted(result["tour"][:-1]), [0, 1, 2, 3])
            self.assertEqual(result["cost"], 4)

    def test_guarantee_is_withdrawn_on_nonmetric_input(self):
        self.assertEqual(solve("double-tree", SQUARE)[1]["guarantee"], "cost <= 2 * optimum")
        self.assertEqual(solve("double-tree", NONMETRIC)[1]["guarantee"], "none")
        code, result = solve("double-tree", NONMETRIC, "--require-metric", "yes")
        self.assertEqual((code, result["status"]), (3, "invalid_input"))

    def test_invalid_input_is_reported(self):
        for text in ("", "2\n0 1 2 0\n", "2\n0 -1 -1 0\n", "2\n0 x x 0\n", "3\n0 1\n"):
            code, result = solve("held-karp", text)
            self.assertEqual((code, result["status"]), (3, "invalid_input"))

    def test_limits_have_their_own_exit_codes(self):
        _, instance = run("gen", "--family", "uniform", "--n", "18", "--seed", "1")
        code, result = solve("brute-force", instance, "--time-limit", "0.05")
        self.assertEqual((code, result["status"]), (4, "timeout"))
        code, result = solve("held-karp", instance, "--memory-limit-mb", "1")
        self.assertEqual((code, result["status"]), (5, "memory_limit"))

    def test_generator_is_reproducible(self):
        arguments = ("gen", "--family", "clustered", "--n", "9", "--seed", "3")
        self.assertEqual(run(*arguments), run(*arguments))

    def test_usage_errors(self):
        self.assertEqual(run()[0], 2)
        self.assertEqual(run("solve", "--algo", "held-karp")[0], 2)
        self.assertEqual(run("solve", "--algo", "magic", "--input", "-", stdin=SQUARE)[0], 2)
        self.assertEqual(run("gen", "--family", "uniform", "--n", "x", "--seed", "1")[0], 2)
        self.assertEqual(run("gen", "--family", "trap", "--n", "3", "--seed", "1")[0], 2)


if __name__ == "__main__":
    BINARY = sys.argv.pop()
    unittest.main()
