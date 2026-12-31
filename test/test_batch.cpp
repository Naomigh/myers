#include "distance_batch.hpp"
#include "distance_batch.hpp"
#include "distance.hpp"
#include <algorithm>
#include <cstdint>
#include <iostream>
#include <numeric>
#include <random>
#include <stdexcept>
#include <vector>

std::size_t oracle(const std::string& p, const std::string& t) {
    std::vector<std::size_t> row(p.size() + 1);
    std::iota(row.begin(), row.end(), std::size_t{0});
    for (std::size_t j = 0; j < t.size(); ++j) {
        auto diagonal = row[0];
        row[0] = j + 1;
        for (std::size_t i = 0; i < p.size(); ++i) {
            auto old = row[i+1];
            row[i+1] = std::min({old + 1, row[i] + 1, diagonal + (p[i] != t[j])});
            diagonal = old;
        }
    }
    return row.back();
}

int main() {
    std::size_t batches = 0, pairs = 0;
    Distance scalar;
    auto check = [&](const myers::StringBatch& p, const myers::StringBatch& t) {
        const auto actual = myers::distance_batch4_avx2(p, t);
        ++batches;
        for (std::size_t lane = 0; lane < 4; ++lane) {
            const auto want = oracle(p[lane], t[lane]);
            if (actual[lane] != want || scalar.compute(p[lane], t[lane]) != want)
                throw std::runtime_error("Mismatch: batch=" + std::to_string(batches)
                    + " lane=" + std::to_string(lane) + " expected=" + std::to_string(want)
                    + " actual=" + std::to_string(actual[lane]));
            ++pairs;
        }
        return actual;
    };
    try {
        myers::StringBatch p, t;
        if (!myers::avx2_available()) throw std::runtime_error("AVX2 unavailable");
        p = {"a","ab","a","aa"};
        t = {"ax","ab","xa","aa"};
        const auto mixed = check(p,t);
        if (mixed != myers::DistanceBatch{1,0,1,0}) throw std::runtime_error("Mixed score update");
        std::cout << "Native mixed result: 1 0 1 0\n";
        for (int k = 0; k < 3; ++k) {
            auto badp = p, badt = t;
            if (k == 0) badp[3].clear();
            if (k == 1) badp[1] = std::string(65, 'a');
            if (k == 2) badt[2] += 'b';
            try { (void)myers::distance_batch4_avx2(badp, badt); return 3; }
            catch (const std::invalid_argument&) {}
        }
        std::cout << "All argument checks passed\n";
        // All byte values, including embedded NUL and signed-char high bytes.
        for (unsigned base = 0; base < 65536; base += 4) {
            for (unsigned lane = 0; lane < 4; ++lane) {
                unsigned value = base + lane;
                p[lane] = std::string(1, static_cast<char>(value >> 8));
                t[lane] = std::string(1, static_cast<char>(value & 255));
            }
            check(p, t);
        }
        const std::size_t lengths[] = {1, 32, 63, 64};
        for (std::size_t n : {0U, 1U, 2U, 31U, 32U, 63U, 64U, 65U, 129U, 4096U}) {
            for (unsigned lane = 0; lane < 4; ++lane)
                p[lane] = std::string(lengths[lane], static_cast<char>(lane));
            for (unsigned lane = 0; lane < 4; ++lane)
                t[lane] = std::string(n, static_cast<char>(lane));
            check(p, t);
            for (unsigned lane = 0; lane < 4; ++lane)
                t[lane] = std::string(n, static_cast<char>(lane + 8));
            check(p, t);
        }
        // Edits at every bit, including the sign bit of each lane.
        for (std::size_t bit = 0; bit < 64; ++bit) {
            for (unsigned lane = 0; lane < 4; ++lane) {
                p[lane] = std::string(64, static_cast<char>(lane));
                t[lane] = p[lane];
                t[lane][bit] = static_cast<char>(lane + 8);
            }
            check(p, t);
            for (unsigned lane = 0; lane < 4; ++lane) {
                t[lane] = p[lane];
                t[lane].erase(bit, 1);
            }
            check(p, t);
            for (unsigned lane = 0; lane < 4; ++lane) {
                t[lane] = p[lane];
                t[lane].insert(bit, 1, static_cast<char>(lane + 8));
            }
            check(p, t);
        }
        std::mt19937_64 rng(20261231);
        auto random_string = [&](std::size_t n, unsigned alphabet) {
            std::string s(n, '\0');
            for (auto& c : s) c = static_cast<char>(rng() % alphabet);
            return s;
        };
        for (unsigned iteration = 0; iteration < 4000; ++iteration) {
            const auto n = static_cast<std::size_t>(rng() % 258);
            const unsigned alphabet = iteration % 3 == 0 ? 256 : iteration % 3 == 1 ? 4 : 2;
            for (unsigned lane = 0; lane < 4; ++lane) {
                p[lane] = random_string(1 + rng() % 64, alphabet);
                t[lane] = random_string(n, alphabet);
            }
            const auto before = check(p, t);
            if (iteration < 64) {
                const auto changed = iteration % 4;
                p[changed] = random_string(64, 256);
                const auto after = check(p, t);
                for (unsigned lane = 0; lane < 4; ++lane)
                    if (lane != changed && before[lane] != after[lane])
                        throw std::runtime_error("Cross-lane contamination");
            }
        }
        std::cout << "PASS: " << batches << " batches, " << pairs
                  << " pairs matched independent DP and scalar Myers.\n";
    } catch (const std::exception& e) {
        std::cerr << "FAIL: " << e.what() << '\n';
        return 1;
    }
}
