// Self-contained unit and property tests; exits nonzero if any check fails.
#include <fstream>
#include <functional>
#include <iostream>
#include <sstream>
#include <stdexcept>

#include "../src/instances.hpp"
#include "../src/solvers.hpp"

using namespace routeopt;

namespace {

int checks = 0;
int failures = 0;

#define CHECK(condition)                                                              \
    do {                                                                              \
        ++checks;                                                                     \
        if (!(condition)) {                                                           \
            ++failures;                                                               \
            std::cerr << __FILE__ << ':' << __LINE__ << ": failed: " #condition "\n"; \
        }                                                                             \
    } while (false)

const Limits kLimits{60.0, std::size_t{1} << 30};
const std::vector<Family> kMetric = {Family::Uniform, Family::Clustered, Family::Grid};

DistanceMatrix parse(const std::string& text) {
    std::istringstream in(text);
    return readMatrix(in);
}

bool rejects(const std::string& text) {
    try {
        parse(text);
    } catch (const std::invalid_argument&) {
        return true;
    }
    return false;
}

void checkResult(const DistanceMatrix& d, const Result& r) {
    CHECK(r.status == Status::Ok);
    CHECK(isValidTour(d.size(), r.tour));
    CHECK(tourCost(d, r.tour) == r.cost);
}

// Reads the TSPLIB LOWER_DIAG_ROW format used by gr17 and gr21.
DistanceMatrix readTsplib(const std::string& path) {
    std::ifstream in(path);
    if (!in) throw std::runtime_error("cannot open " + path);
    std::string word;
    int n = 0;
    while (in >> word && word != "EDGE_WEIGHT_SECTION") {
        if (word == "DIMENSION:") in >> n;
    }
    DistanceMatrix d(n);
    for (int i = 0; i < n; ++i) {
        for (int j = 0; j <= i; ++j) {
            Cost value = 0;
            in >> value;
            d.setSymmetric(i, j, value);
        }
    }
    if (!in) throw std::runtime_error("truncated " + path);
    requireValidMatrix(d);
    return d;
}

void testTrivialSizes() {
    for (const char* text : {"1\n0", "2\n0 7\n7 0", "3\n0 3 4\n3 0 5\n4 5 0"}) {
        const DistanceMatrix d = parse(text);
        const Cost expected = d.size() == 1 ? 0 : d.size() == 2 ? 14 : 12;
        const Result nn = solveNearestNeighbor(d);
        for (const Result& r : {solveBruteForce(d, kLimits), solveHeldKarp(d, kLimits),
                                solveDoubleTree(d), nn, improveTwoOpt(d, nn, 0)}) {
            checkResult(d, r);
            CHECK(r.cost == expected);
        }
        CHECK(oneTreeLowerBound(d, expected) <= expected);
    }
}

void testHandWorkedInstance() {
    // Unit square with diagonal 2: the optimum walks the perimeter, cost 4.
    const DistanceMatrix d = parse("4\n0 1 2 1\n1 0 1 2\n2 1 0 1\n1 2 1 0");
    CHECK(solveBruteForce(d, kLimits).cost == 4);
    CHECK(solveHeldKarp(d, kLimits).cost == 4);
    CHECK(treeWeight(d, minimumSpanningTree(d)) == 3);
    // 2-opt must untangle the crossing tour 0-2-1-3.
    Result crossed;
    crossed.tour = {0, 2, 1, 3};
    crossed.cost = tourCost(d, crossed.tour);
    CHECK(crossed.cost == 6);
    CHECK(improveTwoOpt(d, crossed, 0).cost == 4);
}

void testTiesAndZeroDistances() {
    const DistanceMatrix equal = parse("5\n0 1 1 1 1\n1 0 1 1 1\n1 1 0 1 1\n1 1 1 0 1\n1 1 1 1 0");
    CHECK(solveHeldKarp(equal, kLimits).cost == 5);
    CHECK(solveDoubleTree(equal).cost == 5);
    const DistanceMatrix zero = parse("3\n0 0 0\n0 0 0\n0 0 0");
    CHECK(solveHeldKarp(zero, kLimits).cost == 0);
    CHECK(solveBruteForce(zero, kLimits).cost == 0);
    CHECK(!isMetric(zero));                 // Distinct locations need positive distance.
}

void testAgainstOracle() {
    for (Family family : {Family::Uniform, Family::Clustered, Family::Grid,
                          Family::RandomNonmetric, Family::Trap}) {
        for (int n = family == Family::Trap ? 5 : 3; n <= 9; ++n) {
            for (std::uint64_t seed = 1; seed <= 25; ++seed) {
                const DistanceMatrix d = generate(family, n, 5000 + seed, 50);
                requireValidMatrix(d);
                const Result oracle = solveBruteForce(d, kLimits);
                const Result dp = solveHeldKarp(d, kLimits);
                const Result tree = solveDoubleTree(d);
                const Result greedy = solveNearestNeighbor(d);
                const Result local = improveTwoOpt(d, greedy, 0);
                for (const Result& r : {oracle, dp, tree, greedy, local}) checkResult(d, r);
                CHECK(dp.cost == oracle.cost);
                CHECK(tree.cost >= oracle.cost);
                CHECK(greedy.cost >= oracle.cost);
                CHECK(local.cost <= greedy.cost && local.cost >= oracle.cost);
                CHECK(oneTreeLowerBound(d, greedy.cost) <= oracle.cost);
                if (family == Family::Trap) CHECK(oracle.cost == 2 * n - 2);
            }
        }
    }
}

void testMetricGuarantee() {
    for (Family family : kMetric) {
        for (int n : {5, 12, 15, 60, 150}) {
            for (std::uint64_t seed = 1; seed <= 10; ++seed) {
                const DistanceMatrix d = generate(family, n, 7000 + seed);
                CHECK(isMetric(d));
                const Cost mst = treeWeight(d, minimumSpanningTree(d));
                const Cost tour = solveDoubleTree(d).cost;
                CHECK(tour <= 2 * mst);     // The stronger inequality used in the proof.
                if (n <= 15) CHECK(mst < solveHeldKarp(d, kLimits).cost);
            }
        }
    }
}

void testNonmetricBreaksGuarantee() {
    CHECK(!isMetric(generate(Family::RandomNonmetric, 3, 1)));
    CHECK(isMetric(generate(Family::Trap, 12, 1, 2)));
    const DistanceMatrix d = generate(Family::Trap, 12, 1, 1000);
    CHECK(!isMetric(d));
    CHECK(solveDoubleTree(d).cost > 2 * solveHeldKarp(d, kLimits).cost);
}

void testTsplib(const std::string& directory) {
    CHECK(solveHeldKarp(readTsplib(directory + "/gr17.tsp"), kLimits).cost == 2085);
    CHECK(solveHeldKarp(readTsplib(directory + "/gr21.tsp"), kLimits).cost == 2707);
}

void testLimits() {
    const DistanceMatrix d = generate(Family::Uniform, 22, 1);
    const Result slow = solveBruteForce(d, {0.02, std::size_t{1} << 30});
    CHECK(slow.status == Status::Timeout && slow.tour.empty());
    CHECK(solveHeldKarp(d, {0.0, std::size_t{1} << 30}).status == Status::Timeout);
    CHECK(solveHeldKarp(d, {60.0, 1000}).status == Status::MemoryLimit);
    CHECK(solveHeldKarp(generate(Family::Uniform, 80, 1), kLimits).status == Status::MemoryLimit);
    TwoOptStats stats;
    improveTwoOpt(d, solveNearestNeighbor(d), 10, &stats);
    CHECK(stats.evaluations == 10 && !stats.locallyOptimal);
}

void testInputValidation() {
    CHECK(rejects(""));                              // Empty.
    CHECK(rejects("0"));                             // No locations.
    CHECK(rejects("-3"));
    CHECK(rejects("2\n0 1 1"));                      // Too few values.
    CHECK(rejects("2\n0 1 1 0 0"));                  // Too many values.
    CHECK(rejects("2\n0 1 2 0"));                    // Asymmetric.
    CHECK(rejects("2\n0 -1 -1 0"));                  // Negative.
    CHECK(rejects("2\n1 1 1 0"));                    // Nonzero diagonal.
    CHECK(rejects("2\n0 1.5 1.5 0"));                // Not an integer.
    CHECK(rejects("2\n0 nan nan 0"));
    CHECK(rejects("2\n0 4611686018427387904 4611686018427387904 0"));   // Overflow risk.
    CHECK(parse("# comment\n2 # n\n0 5\n5 0\n")(0, 1) == 5);
}

void testGeneratorsAreDeterministic() {
    std::ostringstream first, second, other;
    writeMatrix(first, generate(Family::Clustered, 20, 42), "x");
    writeMatrix(second, generate(Family::Clustered, 20, 42), "x");
    writeMatrix(other, generate(Family::Clustered, 20, 43), "x");
    CHECK(first.str() == second.str());
    CHECK(first.str() != other.str());
    std::istringstream in(first.str());
    std::ostringstream roundTrip;
    writeMatrix(roundTrip, readMatrix(in), "x");
    CHECK(roundTrip.str() == first.str());
}

}  // namespace

int main(int argc, char** argv) {
    const std::string data = argc > 1 ? argv[1] : "tests/data";
    const std::vector<std::pair<const char*, std::function<void()>>> tests = {
        {"trivial sizes n = 1, 2, 3", testTrivialSizes},
        {"hand-worked instance", testHandWorkedInstance},
        {"ties and zero distances", testTiesAndZeroDistances},
        {"all solvers against the brute-force oracle", testAgainstOracle},
        {"double-tree <= 2 MST <= 2 OPT on metric input", testMetricGuarantee},
        {"non-metric input breaks the guarantee", testNonmetricBreaksGuarantee},
        {"TSPLIB gr17 and gr21 published optima", [&] { testTsplib(data); }},
        {"timeouts, memory limit and budgets", testLimits},
        {"invalid input is rejected", testInputValidation},
        {"generators are deterministic", testGeneratorsAreDeterministic},
    };
    for (const auto& [name, test] : tests) {
        const int before = failures;
        test();
        std::cout << (failures == before ? "PASS  " : "FAIL  ") << name << '\n';
    }
    std::cout << checks << " checks, " << failures << " failures\n";
    return failures == 0 ? 0 : 1;
}
