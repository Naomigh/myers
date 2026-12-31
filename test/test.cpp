#include "distance.hpp"
#include "distance.hpp" // Verify that repeated inclusion is safe.

#include <algorithm>
#include <array>
#include <cstdint>
#include <exception>
#include <iomanip>
#include <iostream>
#include <numeric>
#include <random>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

namespace {

// Independent scalar DP oracle. Storage is one row over the pattern.
std::size_t reference(const std::string& pattern, const std::string& text) {
    std::vector<std::size_t> row(pattern.size() + 1);
    std::iota(row.begin(), row.end(), std::size_t{0});
    for (std::size_t j = 0; j < text.size(); ++j) {
        std::size_t diagonal = row[0];
        row[0] = j + 1;
        for (std::size_t i = 0; i < pattern.size(); ++i) {
            const std::size_t previous = row[i + 1];
            row[i + 1] = std::min({previous + 1, row[i] + 1,
                                   diagonal + (pattern[i] != text[j])});
            diagonal = previous;
        }
    }
    return row.back();
}

std::string preview(const std::string& value) {
    std::ostringstream out;
    out << "length=" << value.size() << " hex=";
    for (std::size_t i = 0; i < std::min(value.size(), std::size_t{80}); ++i) {
        out << std::hex << std::setfill('0') << std::setw(2)
            << static_cast<unsigned int>(static_cast<unsigned char>(value[i]));
    }
    if (value.size() > 80) out << "...";
    return out.str();
}

struct Tests {
    Distance distance;
    std::size_t cases = 0;
    std::size_t calls = 0;

    void expected(const std::string& a, const std::string& b, std::size_t want) {
        ++cases;
        auto verify = [&](std::size_t actual, const char* entry) {
            ++calls;
            if (actual != want) {
                std::ostringstream message;
                message << "case=" << cases << " entry=" << entry
                        << " expected=" << want << " actual=" << actual
                        << "\npattern: " << preview(a) << "\ntext: " << preview(b);
                throw std::runtime_error(message.str());
            }
        };
        verify(distance(a, b), "operator()");
        verify(distance.compute(a, b), "compute()");
        verify(distance(b, a), "operator() reversed");
        verify(distance.compute(b, a), "compute() reversed");
    }

    void compare(const std::string& a, const std::string& b) {
        expected(a, b, reference(a, b));
    }

};

} // namespace

int main() {
    try {
        Tests test;
        test.expected("", "", 0);
        test.expected("", "abc", 3);
        test.expected("abc", "", 3);
        test.expected("abc", "abc", 0);
        test.expected("abc", "axc", 1);
        test.expected("abc", "abxc", 1);
        test.expected("abxc", "abc", 1);
        test.expected("kitten", "sitting", 3);
        test.expected("abc", "xabcx", 2);
        test.expected("ab", "ba", 2);
        test.expected("a", std::string(100, 'a'), 99);
        test.expected(std::string("a\0b", 3), std::string("a\0c", 3), 1);

        // Exhaustive binary strings through length 6.
        std::vector<std::string> binary;
        for (std::size_t length = 0; length <= 6; ++length) {
            for (std::size_t bits = 0; bits < (std::size_t{1} << length); ++bits) {
                std::string value(length, 'a');
                for (std::size_t i = 0; i < length; ++i)
                    value[i] = ((bits >> i) & 1U) ? 'b' : 'a';
                binary.push_back(value);
            }
        }
        for (const auto& a : binary)
            for (const auto& b : binary) test.compare(a, b);

        // Every possible pair of byte values, including NUL and high bytes.
        for (unsigned a = 0; a < 256; ++a)
            for (unsigned b = 0; b < 256; ++b)
                test.expected(std::string(1, static_cast<char>(a)),
                              std::string(1, static_cast<char>(b)), a == b ? 0 : 1);

        std::mt19937_64 rng(0x4d79657273546573ULL);
        auto random_string = [&](std::size_t size, unsigned alphabet) {
            std::string value(size, '\0');
            for (char& ch : value) ch = static_cast<char>(rng() % alphabet);
            return value;
        };

        const std::array<std::size_t, 19> pattern_lengths{
            0, 1, 2, 31, 32, 33, 62, 63, 64, 65, 127, 128, 129,
            130, 191, 192, 193, 255, 257};
        const std::array<std::size_t, 13> text_lengths{
            0, 1, 2, 31, 32, 63, 64, 65, 127, 128, 129, 257, 1024};
        for (auto m : pattern_lengths) {
            for (auto n : text_lengths) {
                test.expected(std::string(m, 'a'), std::string(n, 'a'),
                              std::max(m, n) - std::min(m, n));
                test.expected(std::string(m, 'a'), std::string(n, 'b'), std::max(m, n));
                for (unsigned alphabet : {2U, 4U, 256U})
                    test.compare(random_string(m, alphabet), random_string(n, alphabet));
            }
        }

        // Force edits at every bit position, particularly bit 63.
        for (std::size_t m = 1; m <= 130; ++m) {
            const auto a = random_string(m, 256);
            test.expected(a, a, 0);
            for (std::size_t i = 0; i < m; ++i) {
                auto b = a;
                b[i] = static_cast<char>(static_cast<unsigned char>(b[i]) ^ 0x80U);
                test.expected(a, b, 1);
                b = a;
                b.erase(i, 1);
                test.expected(a, b, 1);
            }
            for (std::size_t i = 0; i <= m; ++i) {
                auto b = a;
                b.insert(i, 1, '\0');
                test.expected(a, b, 1);
            }
        }

        for (unsigned iteration = 0; iteration < 10000; ++iteration) {
            const unsigned alphabet = (iteration % 3 == 0) ? 256U
                                    : (iteration % 3 == 1) ? 4U : 2U;
            const auto m = static_cast<std::size_t>(rng() % 65);
            const auto n = static_cast<std::size_t>(rng() % 513);
            test.compare(random_string(m, alphabet), random_string(n, alphabet));
        }

        test.compare(random_string(64, 4), random_string(100000, 4));
        test.expected(std::string(64, 'a'), std::string(1000000, 'a'), 1000000 - 64);
        test.expected(std::string(64, 'a'), std::string(1000000, 'b'), 1000000);
        for (std::size_t m : {65U, 128U, 1000U}) {
            test.compare(std::string(m, 'a'), "");
            test.compare(std::string(m, 'a'), "abc");
        }
        for (unsigned iteration = 0; iteration < 3000; ++iteration) {
            const unsigned alphabet = (iteration % 3 == 0) ? 256U
                                    : (iteration % 3 == 1) ? 4U : 2U;
            const auto m = static_cast<std::size_t>(65 + rng() % 704);
            const auto n = static_cast<std::size_t>(rng() % 1025);
            test.compare(random_string(m, alphabet), random_string(n, alphabet));
        }
        for (std::size_t m : {511U, 512U, 513U, 1023U, 1024U, 1025U, 4095U, 4096U, 4097U}) {
            test.compare(random_string(m, 4), random_string(m + 13, 4));
            // Long carry chains, shifts across many words, partial final word.
            std::string a(m, 'a'), b(m, 'a');
            a.front() = 'b';
            b.back() = 'b';
            test.compare(a, b);
            test.expected(std::string(m, 'a'), std::string(m, 'b'), m);
        }
        // Reuse the same instance after calls with many different lengths.
        test.expected("kitten", "sitting", 3);

        std::cout << "PASS: " << test.cases << " cases, " << test.calls
                  << " distance calls.\n";
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "FAIL: " << error.what() << '\n';
        return 1;
    }
}
